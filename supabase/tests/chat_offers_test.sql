BEGIN;
SELECT plan(8);

-- Seed metadata for tests
-- We will use existing seed users:
-- '11111111-1111-1111-1111-111111111111' is seller (Marcus)
-- '22222222-2222-2222-2222-222222222222' is buyer (Sarah)
-- Listing 'aaaa1111-1111-1111-1111-111111111111' is owned by Marcus, price ₱4,500.00 (450000 cents)

-- Create a chat room for our test
INSERT INTO public.chat_rooms (id, listing_id, buyer_id, seller_id)
VALUES (
  'e0000000-0000-0000-0000-000000000000',
  'aaaa1111-1111-1111-1111-111111111111',
  '22222222-2222-2222-2222-222222222222',
  '11111111-1111-1111-1111-111111111111'
);

-- Test 1: Buyer tries to make an offer below 70% floor (e.g. ₱3,000 on a ₱4,500 listing)
SELECT throws_ok(
  $$
    INSERT INTO public.messages (room_id, sender_id, content, offer_amount_cents)
    VALUES (
      'e0000000-0000-0000-0000-000000000000',
      '22222222-2222-2222-2222-222222222222',
      'Sent lowball offer',
      300000 -- 300000 < (450000 * 0.7 = 315000)
    )
  $$,
  'Offer must be at least 70% of the listing price.',
  'Lowball offer below 70% floor should be blocked'
);

-- Test 2: Seller tries to make an offer. Should fail.
SELECT throws_ok(
  $$
    INSERT INTO public.messages (room_id, sender_id, content, offer_amount_cents)
    VALUES (
      'e0000000-0000-0000-0000-000000000000',
      '11111111-1111-1111-1111-111111111111',
      'Seller makes offer',
      400000
    )
  $$,
  'Only the buyer can make an offer.',
  'Seller should not be allowed to make an offer'
);

-- Test 3: Valid offer succeeds, defaults status to pending
INSERT INTO public.messages (id, room_id, sender_id, content, offer_amount_cents)
VALUES (
  'f0000000-0000-0000-0000-000000000001',
  'e0000000-0000-0000-0000-000000000000',
  '22222222-2222-2222-2222-222222222222',
  'First valid offer',
  350000
);

SELECT results_eq(
  $$ SELECT offer_status FROM public.messages WHERE id = 'f0000000-0000-0000-0000-000000000001' $$,
  $$ VALUES ('pending'::text) $$,
  'Offer status should default to pending'
);

-- Test 4: Inserting a new offer automatically marks the previous one as expired
INSERT INTO public.messages (id, room_id, sender_id, content, offer_amount_cents)
VALUES (
  'f0000000-0000-0000-0000-000000000002',
  'e0000000-0000-0000-0000-000000000000',
  '22222222-2222-2222-2222-222222222222',
  'Second valid offer',
  380000
);

SELECT results_eq(
  $$ SELECT offer_status FROM public.messages WHERE id = 'f0000000-0000-0000-0000-000000000001' $$,
  $$ VALUES ('expired'::text) $$,
  'Previous pending offer should be auto-marked as expired'
);

-- Test 5: Try to exceed 3-offer cap. We have inserted 2 offers. Let's insert the 3rd, it should succeed.
INSERT INTO public.messages (id, room_id, sender_id, content, offer_amount_cents)
VALUES (
  'f0000000-0000-0000-0000-000000000003',
  'e0000000-0000-0000-0000-000000000000',
  '22222222-2222-2222-2222-222222222222',
  'Third valid offer',
  400000
);

-- Now let's try the 4th, it should fail due to rate limit trigger
SELECT throws_ok(
  $$
    INSERT INTO public.messages (room_id, sender_id, content, offer_amount_cents)
    VALUES (
      'e0000000-0000-0000-0000-000000000000',
      '22222222-2222-2222-2222-222222222222',
      'Fourth offer',
      410000
    )
  $$,
  'You have reached the limit of 3 offers for this listing.',
  '4th offer should be blocked by rate limit trigger'
);

-- Set authentication context to seller to test updates
SELECT set_config('request.jwt.claims', '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

-- Test 6: Seller accepts the latest pending offer (id: f0000000-0000-0000-0000-000000000003)
UPDATE public.messages
SET offer_status = 'accepted'
WHERE id = 'f0000000-0000-0000-0000-000000000003';

SELECT results_eq(
  $$ SELECT offer_status FROM public.messages WHERE id = 'f0000000-0000-0000-0000-000000000003' $$,
  $$ VALUES ('accepted'::text) $$,
  'Seller should be able to accept pending offer'
);

-- Test 7: Expiration timestamp should be set to roughly 24 hours on acceptance
SELECT ok(
  (SELECT offer_expires_at > now() + interval '23 hours' AND offer_expires_at <= now() + interval '24 hours' 
   FROM public.messages WHERE id = 'f0000000-0000-0000-0000-000000000003'),
  'Accepted offer expiration window should be auto-set to 24 hours'
);

-- Reset auth context
SELECT set_config('request.jwt.claims', '{}', true);

-- Test 8: Price edit or sale cascades auto-expiration of offers
-- Let's mark the listing as sold
UPDATE public.listings
SET is_sold = true
WHERE id = 'aaaa1111-1111-1111-1111-111111111111';

SELECT results_eq(
  $$ SELECT offer_status FROM public.messages WHERE id = 'f0000000-0000-0000-0000-000000000003' $$,
  $$ VALUES ('expired'::text) $$,
  'Accepted offer should transition to expired when listing is sold'
);

SELECT * FROM finish();
ROLLBACK;
