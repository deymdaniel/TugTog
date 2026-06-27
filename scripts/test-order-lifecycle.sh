#!/bin/bash

# Exit immediately if any command fails, or if a variable is unset
set -euo pipefail

# Parse command line options
PAYMENTS_ONLY=false
DELIVERY_ONLY=false

while [[ $# -gt 0 ]]; do
  case $1 in
    --payments-only)
      PAYMENTS_ONLY=true
      shift
      ;;
    --delivery-only)
      DELIVERY_ONLY=true
      shift
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done


# Work from project root
cd "$(dirname "$0")/.."

echo "========================================="
echo " TugTog Webhook Tier 1 Test Harness"
echo "========================================="

# 1. Check if Supabase local database is running
echo "Checking if Supabase local development is running..."
if ! supabase status > /dev/null 2>&1; then
  echo "Error: Local Supabase environment is not running."
  echo "Please start it using 'supabase start' and try again."
  exit 1
fi
echo "✓ Supabase is running."

# 2. Source environment variables
XENDIT_WEBHOOK_TOKEN=""
if [ -f .env ]; then
  echo "Loading environment from .env..."
  while IFS= read -r line || [ -n "$line" ]; do
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    [[ "$line" =~ ^[[:space:]]*$ ]] && continue
    line=$(echo "$line" | tr -d '\r')
    export "$line"
  done < .env
fi

if [ -z "$XENDIT_WEBHOOK_TOKEN" ] && [ -f supabase/functions/.env ]; then
  echo "Loading environment from supabase/functions/.env..."
  while IFS= read -r line || [ -n "$line" ]; do
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    [[ "$line" =~ ^[[:space:]]*$ ]] && continue
    line=$(echo "$line" | tr -d '\r')
    export "$line"
  done < supabase/functions/.env
fi

XENDIT_WEBHOOK_TOKEN=${XENDIT_WEBHOOK_TOKEN:-"mock_xendit_webhook_token"}
echo "Using Webhook Token: ${XENDIT_WEBHOOK_TOKEN:0:5}... (truncated)"

# 3. Generate UUIDs for test records
echo "Generating unique test IDs..."
SELLER_ID=$(uuidgen | tr '[:upper:]' '[:lower:]')
BUYER_ID=$(uuidgen | tr '[:upper:]' '[:lower:]')
WAITLISTED_BUYER_ID=$(uuidgen | tr '[:upper:]' '[:lower:]')
LISTING_ID=$(uuidgen | tr '[:upper:]' '[:lower:]')
ORDER_ID=$(uuidgen | tr '[:upper:]' '[:lower:]')
ORDER_ID_2=$(uuidgen | tr '[:upper:]' '[:lower:]')
CHAT_ROOM_ID=$(uuidgen | tr '[:upper:]' '[:lower:]')

echo "Seller ID: $SELLER_ID"
echo "Buyer ID: $BUYER_ID"
echo "Waitlisted Buyer ID: $WAITLISTED_BUYER_ID"
echo "Listing ID: $LISTING_ID"
echo "Order 1 ID: $ORDER_ID"
echo "Order 2 ID: $ORDER_ID_2"
echo "Chat Room ID: $CHAT_ROOM_ID"

# Helper function to run sql safely without printing connection info
run_sql() {
  supabase db query "$1" > /dev/null
}

# Setup cleanup trap to ensure test records are removed even on failure
cleanup() {
  echo ""
  echo "========================================="
  echo " Cleaning up test records..."
  echo "========================================="
  
  # Delete in reverse order of dependencies, individually to avoid multi-command prepared statement limits
  run_sql "DELETE FROM public.in_app_notifications WHERE user_id IN ('$BUYER_ID', '$WAITLISTED_BUYER_ID');" || true
  run_sql "DELETE FROM public.messages WHERE room_id = '$CHAT_ROOM_ID';" || true
  run_sql "DELETE FROM public.chat_rooms WHERE id = '$CHAT_ROOM_ID';" || true
  run_sql "DELETE FROM public.listing_waitlists WHERE listing_id = '$LISTING_ID';" || true
  run_sql "DELETE FROM public.escrow_ledger WHERE order_id IN ('$ORDER_ID', '$ORDER_ID_2');" || true
  run_sql "UPDATE public.listings SET order_id = NULL WHERE id = '$LISTING_ID';" || true
  run_sql "DELETE FROM public.orders WHERE id IN ('$ORDER_ID', '$ORDER_ID_2');" || true
  run_sql "DELETE FROM public.listings WHERE id = '$LISTING_ID';" || true
  run_sql "DELETE FROM auth.users WHERE id IN ('$SELLER_ID', '$BUYER_ID', '$WAITLISTED_BUYER_ID');" || true
  
  echo "✓ Cleanup completed."
}
trap cleanup EXIT

# 4. Insert Test Users directly in database
echo "Setting up test user accounts in auth.users..."
run_sql "
  INSERT INTO auth.users (id, instance_id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, is_sso_user)
  VALUES 
    ('$SELLER_ID', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test_seller_$SELLER_ID@example.com', crypt('password123', gen_salt('bf')), now(), '{\"provider\":\"email\",\"providers\":[\"email\"]}', '{\"username\":\"seller_${SELLER_ID:0:8}\",\"full_name\":\"Test Seller\"}', false),
    ('$BUYER_ID', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test_buyer_$BUYER_ID@example.com', crypt('password123', gen_salt('bf')), now(), '{\"provider\":\"email\",\"providers\":[\"email\"]}', '{\"username\":\"buyer_${BUYER_ID:0:8}\",\"full_name\":\"Test Buyer\"}', false),
    ('$WAITLISTED_BUYER_ID', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'waitlisted_buyer_$WAITLISTED_BUYER_ID@example.com', crypt('password123', gen_salt('bf')), now(), '{\"provider\":\"email\",\"providers\":[\"email\"]}', '{\"username\":\"waitlisted_${WAITLISTED_BUYER_ID:0:8}\",\"full_name\":\"Waitlisted Buyer\"}', false);
"

# Update profiles with addresses/phone details for realistic data
run_sql "
  UPDATE public.profiles
  SET shipping_address = '{\"street\": \"123 Seller St\", \"city\": \"Pasig\", \"province\": \"NCR\", \"postal_code\": \"1600\", \"region\": \"NCR\"}',
      phone = '09171112222'
  WHERE id = '$SELLER_ID';
"
run_sql "
  UPDATE public.profiles
  SET shipping_address = '{\"street\": \"456 Buyer Rd\", \"city\": \"Makati\", \"province\": \"NCR\", \"postal_code\": \"1200\", \"region\": \"NCR\"}',
      phone = '09173334444'
  WHERE id = '$BUYER_ID';
"

# 5. Insert Test Listing and Order 1
echo "Setting up test Listing and Order 1..."
ORDER_STATUS="pending_payment"
LISTING_IS_SOLD=false
if [ "$DELIVERY_ONLY" = true ]; then
  ORDER_STATUS="paid_escrow"
  LISTING_IS_SOLD=true
fi

run_sql "
  INSERT INTO public.listings (id, seller_id, title, artist, media_type, condition_grade, grading_method, price_cents, quantity, is_sold)
  VALUES ('$LISTING_ID', '$SELLER_ID', 'Test Vinyl Release', 'Lifecycle Artist', 'Vinyl', 'Mint (M)', 'Visual Grade Only', 250000, 1, $LISTING_IS_SOLD);
"
run_sql "
  INSERT INTO public.orders (id, buyer_id, seller_id, status, total_price_cents, shipping_fee_cents, platform_fee_cents, shipping_address)
  VALUES (
    '$ORDER_ID', '$BUYER_ID', '$SELLER_ID', '$ORDER_STATUS', 265000, 15000, 12500,
    '{\"street\": \"456 Buyer Rd\", \"city\": \"Makati\", \"province\": \"NCR\", \"postal_code\": \"1200\", \"region\": \"NCR\", \"phone\": \"09173334444\"}'
  );
"
run_sql "UPDATE public.listings SET order_id = '$ORDER_ID' WHERE id = '$LISTING_ID';"
run_sql "
  INSERT INTO public.chat_rooms (id, listing_id, buyer_id, seller_id)
  VALUES ('$CHAT_ROOM_ID', '$LISTING_ID', '$BUYER_ID', '$SELLER_ID');
"

if [ "$DELIVERY_ONLY" = false ]; then
  # Verify Order 1 initialized as pending_payment
  INIT_STATUS=$(supabase db query "SELECT status FROM public.orders WHERE id = '$ORDER_ID';" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].status')
  if [ "$INIT_STATUS" != "pending_payment" ]; then
    echo "Error: Expected initial status 'pending_payment', got '$INIT_STATUS'"
    exit 1
  fi
  echo "✓ Order 1 initialized with status 'pending_payment'."
fi


# Define poll_status helper (needed by both flows)
poll_status() {
  local o_id=$1
  local expected=$2
  local max_attempts=5
  local attempt=1
  while [ $attempt -le $max_attempts ]; do
    local current=$(supabase db query "SELECT status FROM public.orders WHERE id = '$o_id'" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].status')
    if [ "$current" = "$expected" ]; then
      return 0
    fi
    sleep 1
    attempt=$((attempt + 1))
  done
  return 1
}

if [ "$DELIVERY_ONLY" = false ]; then
  # 6. POST simulated Xendit webhook PAID payload
  echo "Posting simulated PAID webhook to checkout-webhook..."
  PAID_PAYLOAD=$(cat <<EOF
{
  "id": "mock_inv_${ORDER_ID:0:8}",
  "external_id": "$ORDER_ID",
  "status": "PAID",
  "amount": 265000
}
EOF
)

  WEBHOOK_RES=$(curl -s -w "%{http_code}" -o /dev/null -X POST http://127.0.0.1:54321/functions/v1/checkout-webhook \
    -H "Content-Type: application/json" \
    -H "x-callback-token: $XENDIT_WEBHOOK_TOKEN" \
    -d "$PAID_PAYLOAD")

  if [ "$WEBHOOK_RES" != "200" ]; then
    echo "Error: checkout-webhook returned HTTP status $WEBHOOK_RES"
    exit 1
  fi
  echo "✓ Webhook call succeeded."

  if ! poll_status "$ORDER_ID" "paid_escrow"; then
    FINAL_STATUS=$(supabase db query "SELECT status FROM public.orders WHERE id = '$ORDER_ID'" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].status')
    echo "Error: Order 1 status did not transition to 'paid_escrow'. Current status: $FINAL_STATUS"
    exit 1
  fi
  echo "✓ Verified order status transitioned to 'paid_escrow'."

  # Verify listing is_sold is true
  IS_SOLD=$(supabase db query "SELECT is_sold FROM public.listings WHERE id = '$LISTING_ID';" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].is_sold')
  if [ "$IS_SOLD" != "true" ]; then
    echo "Error: Listing is_sold is not true."
    exit 1
  fi
  echo "✓ Verified listing is_sold set to true."

  # Verify system message was inserted in the chat room
  MSG_COUNT=$(supabase db query "SELECT count(*) FROM public.messages WHERE room_id = '$CHAT_ROOM_ID' AND is_system = true;" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].count')
  if [ "$MSG_COUNT" -eq 0 ]; then
    echo "Error: System notification message was not inserted in the chat room."
    exit 1
  fi
  echo "✓ Verified chat room received system payment message."
fi

if [ "$PAYMENTS_ONLY" = true ]; then
  echo "Payments-only test requested. Exiting successfully early."
  exit 0
fi


# 7. Triggers dispatch-lalamove mock logic
echo "Triggering dispatch-lalamove mock database updates..."
LALAMOVE_ORDER_ID="lala_order_${ORDER_ID:0:8}"
run_sql "
  UPDATE public.orders
  SET status = 'shipped',
      shipping_share_url = 'https://mock.lalamove.com/share/link',
      shipping_provider_order_id = '$LALAMOVE_ORDER_ID',
      tracking_number = '$LALAMOVE_ORDER_ID',
      courier_name = 'Lalamove',
      updated_at = now()
  WHERE id = '$ORDER_ID';
"

# Poll/verify order status changed to shipped
if ! poll_status "$ORDER_ID" "shipped"; then
  echo "Error: Mock dispatch did not transition order status to 'shipped'"
  exit 1
fi
echo "✓ Verified order status transitioned to 'shipped'."

# 8. POSTs simulated DRIVER_ASSIGNED event payload to lalamove-webhook
echo "Posting simulated DRIVER_ASSIGNED event to lalamove-webhook..."
DRIVER_PAYLOAD=$(cat <<EOF
{
  "eventType": "DRIVER_ASSIGNED",
  "data": {
    "order": {
      "orderId": "$LALAMOVE_ORDER_ID",
      "driverId": "DRV-999",
      "driver": {
        "name": "Juan Dela Cruz",
        "phone": "+639170000000",
        "plateNumber": "ABC-1234"
      }
    }
  }
}
EOF
)

LALAMOVE_RES=$(curl -s -w "%{http_code}" -o /dev/null -X POST http://127.0.0.1:54321/functions/v1/lalamove-webhook \
  -H "Content-Type: application/json" \
  -H "Signature: mock_signature_for_local_testing" \
  -d "$DRIVER_PAYLOAD")

if [ "$LALAMOVE_RES" != "200" ]; then
  echo "Error: lalamove-webhook (DRIVER_ASSIGNED) returned HTTP status $LALAMOVE_RES"
  exit 1
fi
echo "✓ Webhook call succeeded."

# Verify driver profile details match mock payload
poll_driver_details() {
  local max_attempts=5
  local attempt=1
  while [ $attempt -le $max_attempts ]; do
    local name=$(supabase db query "SELECT shipping_driver_name FROM public.orders WHERE id = '$ORDER_ID'" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].shipping_driver_name')
    if [ "$name" = "Juan Dela Cruz" ]; then
      return 0
    fi
    sleep 1
    attempt=$((attempt + 1))
  done
  return 1
}

if ! poll_driver_details; then
  echo "Error: Driver details were not updated on the order record."
  exit 1
fi

DRIVER_PLATE=$(supabase db query "SELECT shipping_driver_plate FROM public.orders WHERE id = '$ORDER_ID'" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].shipping_driver_plate')
DRIVER_PHONE=$(supabase db query "SELECT shipping_driver_phone FROM public.orders WHERE id = '$ORDER_ID'" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].shipping_driver_phone')
RAW_STATUS=$(supabase db query "SELECT shipping_status_raw FROM public.orders WHERE id = '$ORDER_ID'" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].shipping_status_raw')

if [ "$DRIVER_PLATE" != "ABC-1234" ] || [ "$DRIVER_PHONE" != "+639170000000" ] || [ "$RAW_STATUS" != "DRIVER_ASSIGNED" ]; then
  echo "Error: Mismatched driver details (Plate: $DRIVER_PLATE, Phone: $DRIVER_PHONE, Raw Status: $RAW_STATUS)"
  exit 1
fi
echo "✓ Verified driver assignment and tracking details updated successfully."

# 9. POSTs simulated COMPLETED event payload to lalamove-webhook
echo "Posting simulated COMPLETED event to lalamove-webhook..."
COMPLETED_PAYLOAD=$(cat <<EOF
{
  "eventType": "ORDER_STATUS_CHANGED",
  "data": {
    "order": {
      "orderId": "$LALAMOVE_ORDER_ID",
      "status": "COMPLETED"
    }
  }
}
EOF
)

LALAMOVE_RES2=$(curl -s -w "%{http_code}" -o /dev/null -X POST http://127.0.0.1:54321/functions/v1/lalamove-webhook \
  -H "Content-Type: application/json" \
  -H "Signature: mock_signature_for_local_testing" \
  -d "$COMPLETED_PAYLOAD")

if [ "$LALAMOVE_RES2" != "200" ]; then
  echo "Error: lalamove-webhook (COMPLETED) returned HTTP status $LALAMOVE_RES2"
  exit 1
fi
echo "✓ Webhook call succeeded."


# Poll database to verify order status changed to delivered
if ! poll_status "$ORDER_ID" "delivered"; then
  FINAL_STATUS=$(supabase db query "SELECT status FROM public.orders WHERE id = '$ORDER_ID'" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].status')
  echo "Error: Order status did not transition to 'delivered'. Current status: $FINAL_STATUS"
  exit 1
fi
echo "✓ Verified order status transitioned to 'delivered'."

if [ "$DELIVERY_ONLY" = true ]; then
  echo "Delivery-only test requested. Exiting successfully early."
  exit 0
fi

# 10. Test waitlist notification / expired reservation flow

echo "========================================="
echo " Testing Waitlist & Expiration Flow..."
echo "========================================="

# Set listing to be unlocked and reset
run_sql "UPDATE public.listings SET is_sold = false, order_id = NULL WHERE id = '$LISTING_ID';"
run_sql "INSERT INTO public.listing_waitlists (listing_id, user_id) VALUES ('$LISTING_ID', '$WAITLISTED_BUYER_ID');"
run_sql "
  INSERT INTO public.orders (id, buyer_id, seller_id, status, total_price_cents, shipping_fee_cents, platform_fee_cents, shipping_address)
  VALUES (
    '$ORDER_ID_2', '$BUYER_ID', '$SELLER_ID', 'pending_payment', 265000, 15000, 12500,
    '{\"street\": \"456 Buyer Rd\", \"city\": \"Makati\", \"province\": \"NCR\", \"postal_code\": \"1200\", \"region\": \"NCR\", \"phone\": \"09173334444\"}'
  );
"
run_sql "UPDATE public.listings SET order_id = '$ORDER_ID_2' WHERE id = '$LISTING_ID';"

# POST simulated EXPIRED event to checkout-webhook
EXPIRED_PAYLOAD=$(cat <<EOF
{
  "id": "mock_inv_${ORDER_ID_2:0:8}",
  "external_id": "$ORDER_ID_2",
  "status": "EXPIRED"
}
EOF
)

EXPIRED_RES=$(curl -s -w "%{http_code}" -o /dev/null -X POST http://127.0.0.1:54321/functions/v1/checkout-webhook \
  -H "Content-Type: application/json" \
  -H "x-callback-token: $XENDIT_WEBHOOK_TOKEN" \
  -d "$EXPIRED_PAYLOAD")

if [ "$EXPIRED_RES" != "200" ]; then
  echo "Error: checkout-webhook (EXPIRED) returned HTTP status $EXPIRED_RES"
  exit 1
fi
echo "✓ Webhook call succeeded."

# Poll database to verify order 2 is cancelled_abandoned
if ! poll_status "$ORDER_ID_2" "cancelled_abandoned"; then
  ORDER2_STATUS=$(supabase db query "SELECT status FROM public.orders WHERE id = '$ORDER_ID_2'" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].status')
  echo "Error: Order 2 status did not transition to 'cancelled_abandoned'. Status: $ORDER2_STATUS"
  exit 1
fi
echo "✓ Verified Order 2 transitioned to 'cancelled_abandoned'."

# Verify listing is unlocked (order_id is NULL)
LISTING_ORDER=$(supabase db query "SELECT order_id FROM public.listings WHERE id = '$LISTING_ID';" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].order_id')
if [ "$LISTING_ORDER" != "null" ] && [ -n "$LISTING_ORDER" ]; then
  echo "Error: Listing's order_id is not null after expiration. Value: $LISTING_ORDER"
  exit 1
fi
echo "✓ Verified listing is unlocked (order_id set to NULL)."

# Verify notification sent to waitlisted buyer
poll_notification() {
  local max_attempts=5
  local attempt=1
  while [ $attempt -le $max_attempts ]; do
    local count=$(supabase db query "SELECT count(*) FROM public.in_app_notifications WHERE user_id = '$WAITLISTED_BUYER_ID';" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].count')
    if [ "$count" -gt 0 ]; then
      return 0
    fi
    sleep 1
    attempt=$((attempt + 1))
  done
  return 1
}

if ! poll_notification; then
  echo "Error: No in-app notification sent to the waitlisted user."
  exit 1
fi
echo "✓ Verified waitlisted buyer notified."

# Verify waitlist entry is deleted
WAITLIST_COUNT=$(supabase db query "SELECT count(*) FROM public.listing_waitlists WHERE listing_id = '$LISTING_ID';" --output json 2>/dev/null | sed -n '/^{$/,/^}$/p' | jq -r '.rows[0].count')
if [ "$WAITLIST_COUNT" -ne 0 ]; then
  echo "Error: Waitlist entry was not cleared."
  exit 1
fi
echo "✓ Verified waitlist entry cleared."

echo ""
echo "========================================="
echo " All Webhook Tier 1 Simulation Tests PASSED!"
echo "========================================="
exit 0
