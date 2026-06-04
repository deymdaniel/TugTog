import urllib.request
import urllib.error
import json
import subprocess
import sys

# Constants
ANON_KEY = "sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH"
FUNCTION_URL = "http://127.0.0.1:54321/functions/v1/checkout-session"

def run_sql(sql):
    """Runs a SQL statement using the local Supabase CLI."""
    proc = subprocess.Popen(
        ["supabase", "db", "query", sql],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True
    )
    stdout, stderr = proc.communicate()
    if proc.returncode != 0:
        print(f"SQL execution failed: {stderr}")
        sys.exit(1)
    
    # Try to parse row json if present
    try:
        data = json.loads(stdout)
        return data.get("rows", [])
    except json.JSONDecodeError:
        return stdout

def get_auth_token(email, password="password123"):
    """Logs in the user via local GoTrue API and returns the access token."""
    url = "http://127.0.0.1:54321/auth/v1/token?grant_type=password"
    data = {
        "email": email,
        "password": password
    }
    req = urllib.request.Request(
        url,
        data=json.dumps(data).encode("utf-8"),
        headers={
            "apikey": ANON_KEY,
            "Content-Type": "application/json"
        },
        method="POST"
    )
    try:
        with urllib.request.urlopen(req) as response:
            res_data = json.loads(response.read().decode("utf-8"))
            return res_data["access_token"]
    except urllib.error.HTTPError as e:
        print(f"Login failed for {email}: {e.code} - {e.read().decode('utf-8')}")
        sys.exit(1)
    except Exception as e:
        print(f"Failed to login user {email}: {e}")
        sys.exit(1)

def call_checkout(token, listing_id, region="NCR"):
    """Invokes the local checkout-session Edge Function."""
    data = {
        "listing_id": listing_id,
        "shipping_address": {
            "street": "123 Test St",
            "city": "Manila",
            "province": "Metro Manila",
            "postal_code": "1000",
            "region": region
        }
    }
    req = urllib.request.Request(
        FUNCTION_URL,
        data=json.dumps(data).encode("utf-8"),
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json"
        },
        method="POST"
    )
    try:
        with urllib.request.urlopen(req) as response:
            return response.status, json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read().decode("utf-8"))

def main():
    print("=== Phase 3 Checkout Offer Integration Verification ===")
    
    listing_id = "aaaa1111-1111-1111-1111-111111111111"
    buyer_with_offer = "22222222-2222-2222-2222-222222222222" # Sarah
    buyer_no_offer = "33333333-3333-3333-3333-333333333333"   # David Chen
    
    # 1. Reset DB state and fix local GoTrue NULL scan bugs
    print("Resetting database state and fixing auth table NULL constraints...")
    run_sql(f"""
    DO $$
    BEGIN
        -- Clean up previous locked states/orders
        UPDATE public.listings 
        SET order_id = NULL, locked_until = NULL, is_sold = false 
        WHERE id = '{listing_id}';
        
        DELETE FROM public.orders 
        WHERE buyer_id IN ('{buyer_with_offer}', '{buyer_no_offer}') 
          AND seller_id = '11111111-1111-1111-1111-111111111111';

        DELETE FROM public.chat_rooms 
        WHERE listing_id = '{listing_id}' AND buyer_id = '{buyer_with_offer}';

        -- Fix GoTrue NULL column scan bugs in Postgres 17+ local CLI
        UPDATE auth.users SET 
          confirmation_token = COALESCE(confirmation_token, ''),
          recovery_token = COALESCE(recovery_token, ''),
          email_change_token_new = COALESCE(email_change_token_new, ''),
          email_change = COALESCE(email_change, ''),
          phone_change = COALESCE(phone_change, ''),
          phone_change_token = COALESCE(phone_change_token, ''),
          email_change_token_current = COALESCE(email_change_token_current, ''),
          reauthentication_token = COALESCE(reauthentication_token, '');
    END $$;
    """)
    
    # 2. Seed active accepted offer for buyer_with_offer
    print("Seeding chat room and accepted offer (₱3,500.00)...")
    run_sql(f"""
    DO $$
    BEGIN
        INSERT INTO public.chat_rooms (id, listing_id, buyer_id, seller_id)
        VALUES (
            'e9999999-9999-9999-9999-999999999999',
            '{listing_id}',
            '{buyer_with_offer}',
            '11111111-1111-1111-1111-111111111111'
        );
        
        -- Insert standard message
        INSERT INTO public.messages (id, room_id, sender_id, content)
        VALUES (
            'f9999999-9999-9999-9999-999999999991',
            'e9999999-9999-9999-9999-999999999999',
            '{buyer_with_offer}',
            'Hello'
        );
        
        -- Insert accepted offer
        INSERT INTO public.messages (id, room_id, sender_id, content, offer_amount_cents)
        VALUES (
            'f9999999-9999-9999-9999-999999999992',
            'e9999999-9999-9999-9999-999999999999',
            '{buyer_with_offer}',
            'Offer 3500',
            350000
        );
        
        -- Update it to 'accepted'
        UPDATE public.messages
        SET offer_status = 'accepted',
            offer_expires_at = now() + interval '24 hours'
        WHERE id = 'f9999999-9999-9999-9999-999999999992';
    END $$;
    """)
    
    # 3. Retrieve valid active JWTs
    print("Retrieving real user authentication tokens from GoTrue...")
    token_offer = get_auth_token("sarah_spins@test.com")
    token_no_offer = get_auth_token("vinyl_junkie88@test.com")
    
    # Test 1: Buyer WITH an accepted offer
    print("\n--- Test 1: Checkout WITH Accepted Offer ---")
    status, result = call_checkout(token_offer, listing_id)
    if status != 200:
        print(f"Error calling checkout: {result}")
        sys.exit(1)
        
    order_id = result.get("order_id")
    print(f"Successfully generated checkout session. Order ID: {order_id}")
    
    # Assert Order prices in DB
    order_rows = run_sql(f"SELECT total_price_cents, shipping_fee_cents, platform_fee_cents FROM public.orders WHERE id = '{order_id}';")
    if not order_rows:
        print("Error: Order not found in database.")
        sys.exit(1)
        
    order = order_rows[0]
    total = order.get("total_price_cents")
    shipping = order.get("shipping_fee_cents")
    platform = order.get("platform_fee_cents")
    item_price = total - shipping - platform
    
    print(f"Database Order Details:")
    print(f"  - Item Price (Negotiated): ₱{item_price / 100:.2f}")
    print(f"  - Shipping Fee: ₱{shipping / 100:.2f}")
    print(f"  - Platform Fee (5%): ₱{platform / 100:.2f}")
    print(f"  - Grand Total: ₱{total / 100:.2f}")
    
    assert item_price == 350000, f"Expected item price to be 350000 cents (₱3,500.00), got {item_price}"
    assert platform == 17500, f"Expected platform fee to be 17500 cents (₱175.00), got {platform}"
    assert total == 375500, f"Expected total to be 375500 cents (₱3,755.00), got {total}"
    print("✅ Test 1 Passed: Correct accepted offer pricing applied.")
    
    # 4. Reset lock status to test the next checkout session
    print("\nUnlocking listing for next test...")
    run_sql(f"""
        UPDATE public.listings 
        SET order_id = NULL, locked_until = NULL 
        WHERE id = '{listing_id}';
    """)
    
    # Test 2: Buyer WITHOUT an accepted offer
    print("\n--- Test 2: Checkout WITHOUT Offer (Standard Price) ---")
    status2, result2 = call_checkout(token_no_offer, listing_id)
    if status2 != 200:
        print(f"Error calling checkout: {result2}")
        sys.exit(1)
        
    order_id2 = result2.get("order_id")
    print(f"Successfully generated checkout session. Order ID: {order_id2}")
    
    # Assert Order prices in DB
    order_rows2 = run_sql(f"SELECT total_price_cents, shipping_fee_cents, platform_fee_cents FROM public.orders WHERE id = '{order_id2}';")
    if not order_rows2:
        print("Error: Order not found in database.")
        sys.exit(1)
        
    order2 = order_rows2[0]
    total2 = order2.get("total_price_cents")
    shipping2 = order2.get("shipping_fee_cents")
    platform2 = order2.get("platform_fee_cents")
    item_price2 = total2 - shipping2 - platform2
    
    print(f"Database Order Details:")
    print(f"  - Item Price (Standard): ₱{item_price2 / 100:.2f}")
    print(f"  - Shipping Fee: ₱{shipping2 / 100:.2f}")
    print(f"  - Platform Fee (5%): ₱{platform2 / 100:.2f}")
    print(f"  - Grand Total: ₱{total2 / 100:.2f}")
    
    assert item_price2 == 450000, f"Expected item price to be 450000 cents (₱4,500.00), got {item_price2}"
    assert platform2 == 22500, f"Expected platform fee to be 22500 cents (₱225.00), got {platform2}"
    assert total2 == 480500, f"Expected total to be 480500 cents (₱4,805.00), got {total2}"
    print("✅ Test 2 Passed: Correct standard pricing applied.")
    
    # 5. Clean up seeded data
    print("\nCleaning up test data...")
    run_sql(f"""
    DO $$
    BEGIN
        UPDATE public.listings 
        SET order_id = NULL, locked_until = NULL, is_sold = false 
        WHERE id = '{listing_id}';
        
        DELETE FROM public.orders 
        WHERE buyer_id IN ('{buyer_with_offer}', '{buyer_no_offer}') 
          AND seller_id = '11111111-1111-1111-1111-111111111111';

        DELETE FROM public.chat_rooms 
        WHERE id = 'e9999999-9999-9999-9999-999999999999';
    END $$;
    """)
    
    print("\n🎉 ALL TESTS PASSED SUCCESSFULLY! Phase 3 checkout negotiation integration is fully verified.")

if __name__ == "__main__":
    main()
