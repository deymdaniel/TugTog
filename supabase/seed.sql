-- Seed script for local development - Populated with realistic data

-- ==========================================
-- 1. Create Users
-- ==========================================
INSERT INTO auth.users (
  id, instance_id, aud, role, email, encrypted_password, email_confirmed_at, last_sign_in_at, 
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, is_sso_user,
  confirmation_token, recovery_token, email_change_token_new, email_change, 
  phone_change, phone_change_token, email_change_token_current, reauthentication_token
) VALUES
  ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'marcus_records@test.com', crypt('password123', gen_salt('bf')), now(), now(), '{"provider":"email","providers":["email"]}', '{"username":"marcus_records","full_name":"Marcus Trenton","avatar_url":"https://i.pravatar.cc/150?u=1111"}', now(), now(), false, '', '', '', '', '', '', '', ''),
  ('22222222-2222-2222-2222-222222222222', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'sarah_spins@test.com', crypt('password123', gen_salt('bf')), now(), now(), '{"provider":"email","providers":["email"]}', '{"username":"sarah_spins","full_name":"Sarah Jenkins","avatar_url":"https://i.pravatar.cc/150?u=2222"}', now(), now(), false, '', '', '', '', '', '', '', ''),
  ('33333333-3333-3333-3333-333333333333', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'vinyl_junkie88@test.com', crypt('password123', gen_salt('bf')), now(), now(), '{"provider":"email","providers":["email"]}', '{"username":"vinyl_junkie88","full_name":"David Chen","avatar_url":"https://i.pravatar.cc/150?u=3333"}', now(), now(), false, '', '', '', '', '', '', '', ''),
  ('44444444-4444-4444-4444-444444444444', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'cd_collector@test.com', crypt('password123', gen_salt('bf')), now(), now(), '{"provider":"email","providers":["email"]}', '{"username":"cd_collector","full_name":"Emma Watson","avatar_url":"https://i.pravatar.cc/150?u=4444"}', now(), now(), false, '', '', '', '', '', '', '', ''),
  ('55555555-5555-5555-5555-555555555555', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'tokyo_groove@test.com', crypt('password123', gen_salt('bf')), now(), now(), '{"provider":"email","providers":["email"]}', '{"username":"tokyo_groove","full_name":"Kenji Sato","avatar_url":"https://i.pravatar.cc/150?u=5555"}', now(), now(), false, '', '', '', '', '', '', '', ''),
  ('66666666-6666-6666-6666-666666666666', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'testbuyer@test.com', crypt('password123', gen_salt('bf')), now(), now(), '{"provider":"email","providers":["email"]}', '{"username":"test_buyer","full_name":"Test Buyer","avatar_url":"https://i.pravatar.cc/150?u=6666"}', now(), now(), false, '', '', '', '', '', '', '', ''),
  ('77777777-7777-7777-7777-777777777777', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'testseller@test.com', crypt('password123', gen_salt('bf')), now(), now(), '{"provider":"email","providers":["email"]}', '{"username":"test_seller","full_name":"Test Seller","avatar_url":"https://i.pravatar.cc/150?u=7777"}', now(), now(), false, '', '', '', '', '', '', '', '');

-- Set Pro Roles & Default Seller Shipping Addresses
UPDATE public.profiles SET 
  role = 'seller_pro',
  shipping_address = '{"street": "123 Taft Ave", "city": "Manila", "province": "Metro Manila", "postal_code": "1000", "region": "NCR", "latitude": 14.5995, "longitude": 120.9842}'::jsonb
WHERE id IN ('11111111-1111-1111-1111-111111111111', '55555555-5555-5555-5555-555555555555');

UPDATE public.profiles SET 
  shipping_address = '{"street": "456 Katipunan Ave", "city": "Quezon City", "province": "Metro Manila", "postal_code": "1108", "region": "NCR", "latitude": 14.6488, "longitude": 121.0743}'::jsonb
WHERE id IN ('22222222-2222-2222-2222-222222222222', '33333333-3333-3333-3333-333333333333', '44444444-4444-4444-4444-444444444444', '66666666-6666-6666-6666-666666666666', '77777777-7777-7777-7777-777777777777');

-- ==========================================
-- 2. Seed Listings (Active & Sold)
-- ==========================================
INSERT INTO public.listings (
  id, seller_id, title, artist, media_type, release_year, genre, condition_grade, grading_method, price_cents, quantity, cover_art_url, is_staff_pick, is_sold, notes
) VALUES
  -- Marcus Records (1111...)
  ('aaaa1111-1111-1111-1111-111111111111', '11111111-1111-1111-1111-111111111111', 'Random Access Memories', 'Daft Punk', 'Vinyl', 2013, ARRAY['Electronic', 'Pop', 'Disco'], 'Mint (M)', 'Visual Grade Only', 450000, 1, 'https://coverartarchive.org/release-group/aa997ea0-2936-40bd-884d-3af8a0e064dc/front', true, false, 'Sealed 180g double vinyl. Pristine condition.'),
  ('aaaa1111-2222-1111-1111-111111111111', '11111111-1111-1111-1111-111111111111', 'The Dark Side Of The Moon', 'Pink Floyd', 'Vinyl', 1973, ARRAY['Rock', 'Progressive Rock'], 'Very Good Plus (VG+)', 'Play-Tested', 320000, 1, 'https://coverartarchive.org/release-group/f5093c06-23e3-404f-aeaa-40f72885ee3a/front', true, false, 'Original UK pressing. Includes posters and stickers. Plays beautifully with minimal surface noise.'),
  ('aaaa1111-3333-1111-1111-111111111111', '11111111-1111-1111-1111-111111111111', 'Rumours', 'Fleetwood Mac', 'Vinyl', 1977, ARRAY['Rock', 'Pop'], 'Good (G)', 'Play-Tested', 150000, 1, 'https://coverartarchive.org/release-group/416bb5e5-c7d1-3977-8fd7-7c9daf6c2be6/front', false, false, 'Has some surface scratches but plays all the way through without skipping. Great starter copy.'),
  ('aaaa1111-4444-1111-1111-111111111111', '11111111-1111-1111-1111-111111111111', 'OK Computer', 'Radiohead', 'Vinyl', 1997, ARRAY['Rock', 'Alternative'], 'Near Mint (NM)', 'Play-Tested', 550000, 1, 'https://coverartarchive.org/release-group/b1392450-e666-3926-a536-22c65f834433/front', true, true, 'SOLD - First pressing.'),

  -- Sarah Spins (2222...)
  ('aaaa2222-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'Thriller', 'Michael Jackson', 'Vinyl', 1982, ARRAY['Pop', 'Funk / Soul'], 'Very Good (VG)', 'Visual Grade Only', 280000, 1, 'https://coverartarchive.org/release-group/f32fab67-77dd-3937-addc-9062e28e4c37/front', false, false, 'Original 1982 pressing. Gatefold sleeve has some edge wear.'),
  ('aaaa2222-2222-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'Abbey Road', 'The Beatles', 'Vinyl', 1969, ARRAY['Rock', 'Pop'], 'Near Mint (NM)', 'Play-Tested', 600000, 1, 'https://coverartarchive.org/release-group/9162580e-5df4-32de-80cc-f45a8d8a9b1d/front', true, false, 'Immaculate copy. Kept in anti-static inner sleeves.'),
  ('aaaa2222-3333-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'To Pimp A Butterfly', 'Kendrick Lamar', 'CD', 2015, ARRAY['Hip Hop', 'Jazz'], 'Mint (M)', 'Visual Grade Only', 120000, 2, 'https://coverartarchive.org/release-group/d9103c72-3807-4378-9ce7-b6f3e8fdd547/front', false, false, 'Brand new in jewel case.'),
  ('aaaa2222-4444-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'Nevermind', 'Nirvana', 'CD', 1991, ARRAY['Rock', 'Grunge'], 'Very Good Plus (VG+)', 'Play-Tested', 95000, 1, 'https://coverartarchive.org/release-group/1b022e01-4da6-387b-8658-8678046e4cef/front', false, true, 'SOLD - Plays perfectly.'),

  -- Tokyo Groove (5555...)
  ('aaaa5555-1111-1111-1111-111111111111', '55555555-5555-5555-5555-555555555555', 'Kind Of Blue', 'Miles Davis', 'Vinyl', 1959, ARRAY['Jazz'], 'Near Mint (NM)', 'Play-Tested', 750000, 1, 'https://coverartarchive.org/release-group/8e8a594f-2175-38c7-a871-abb68ec363e7/front', true, false, 'Japanese pressing with Obi strip. Phenomenal sound quality.'),
  ('aaaa5555-2222-1111-1111-111111111111', '55555555-5555-5555-5555-555555555555', 'Enter The Wu-Tang (36 Chambers)', 'Wu-Tang Clan', 'Vinyl', 1993, ARRAY['Hip Hop'], 'Very Good Plus (VG+)', 'Visual Grade Only', 350000, 1, 'https://coverartarchive.org/release-group/610fb60f-900a-3c42-ac7d-f6b6aa8035f9/front', false, false, 'Sleeve has a punch hole, but vinyl is clean.'),
  ('aaaa5555-3333-1111-1111-111111111111', '55555555-5555-5555-5555-555555555555', 'Discovery', 'Daft Punk', 'CD', 2001, ARRAY['Electronic', 'House'], 'Very Good (VG)', 'Play-Tested', 150000, 1, 'https://coverartarchive.org/release-group/48117b90-a16e-34ca-a514-19c702df1158/front', false, false, 'Daft Club card included. Some scuffs on the back of the case.'),
  ('aaaa5555-4444-1111-1111-111111111111', '55555555-5555-5555-5555-555555555555', 'Plastic Beach', 'Gorillaz', 'Vinyl', 2010, ARRAY['Electronic', 'Hip Hop', 'Pop'], 'Mint (M)', 'Visual Grade Only', 420000, 1, 'https://coverartarchive.org/release-group/5a676824-18cd-4f7f-89f0-df21623e2042/front', true, true, 'SOLD - Rare pressing.');

-- ==========================================
-- 3. Seed Orders (Escrow Ledger triggers automatically)
-- ==========================================
INSERT INTO public.orders (
  id, buyer_id, seller_id, status, total_price_cents, shipping_fee_cents, platform_fee_cents, shipping_address
) VALUES
  -- Completed Order 1 (Buyer 3 bought OK Computer from Seller 1)
  ('bbbb1111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', 'completed', 550000, 15000, 27500, '{"street": "123 Vinyl St", "city": "Manila", "zip": "1000", "country": "PH"}'),
  
  -- Completed Order 2 (Buyer 4 bought Nevermind from Seller 2)
  ('bbbb2222-2222-2222-2222-222222222222', '44444444-4444-4444-4444-444444444444', '22222222-2222-2222-2222-222222222222', 'completed', 95000, 12000, 4750, '{"street": "456 CD Ave", "city": "Cebu", "zip": "6000", "country": "PH"}'),
  
  -- Completed Order 3 (Buyer 3 bought Plastic Beach from Seller 5)
  ('bbbb3333-3333-3333-3333-333333333333', '33333333-3333-3333-3333-333333333333', '55555555-5555-5555-5555-555555555555', 'completed', 420000, 18000, 21000, '{"street": "123 Vinyl St", "city": "Manila", "zip": "1000", "country": "PH"}'),
  
  -- In Progress Order (Shipped) (Buyer 4 bought Abbey Road from Seller 2)
  ('bbbb4444-4444-4444-4444-444444444444', '44444444-4444-4444-4444-444444444444', '22222222-2222-2222-2222-222222222222', 'shipped', 600000, 15000, 30000, '{"street": "456 CD Ave", "city": "Cebu", "zip": "6000", "country": "PH"}');

-- Link orders to listings by updating the listings' order_id if you had an order_items table, 
-- but in this schema, is_sold = true is handled at the listing level, and escrow tracks the money.

-- Simulate Escrow Ledger entries for the completed orders
INSERT INTO public.escrow_ledger (order_id, transaction_type, amount_cents, xendit_invoice_id, status) VALUES
  ('bbbb1111-1111-1111-1111-111111111111', 'payment', 565000, 'mock_xendit_1', 'succeeded'),
  ('bbbb2222-2222-2222-2222-222222222222', 'payment', 107000, 'mock_xendit_2', 'succeeded'),
  ('bbbb3333-3333-3333-3333-333333333333', 'payment', 438000, 'mock_xendit_3', 'succeeded'),
  ('bbbb4444-4444-4444-4444-444444444444', 'payment', 615000, 'mock_xendit_4', 'succeeded');

INSERT INTO public.escrow_ledger (order_id, transaction_type, amount_cents, xendit_transfer_id, status) VALUES
  ('bbbb1111-1111-1111-1111-111111111111', 'payout', 537500, 'mock_xendit_transfer_1', 'succeeded'),
  ('bbbb2222-2222-2222-2222-222222222222', 'payout', 102250, 'mock_xendit_transfer_2', 'succeeded'),
  ('bbbb3333-3333-3333-3333-333333333333', 'payout', 417000, 'mock_xendit_transfer_3', 'succeeded');

-- ==========================================
-- 4. Seed Reviews (With grading_accuracy)
-- ==========================================
INSERT INTO public.reviews (
  order_id, reviewer_id, reviewee_id, rating, grading_accuracy, comment
) VALUES
  ('bbbb1111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', 5, 5, 'Record arrived perfectly packaged. Exactly as described. NM means NM with Marcus!'),
  ('bbbb2222-2222-2222-2222-222222222222', '44444444-4444-4444-4444-444444444444', '22222222-2222-2222-2222-222222222222', 4, 3, 'Fast shipping, but the CD case had a small crack not mentioned. Disc plays fine though.'),
  ('bbbb3333-3333-3333-3333-333333333333', '33333333-3333-3333-3333-333333333333', '55555555-5555-5555-5555-555555555555', 5, 5, 'Incredible Japanese pressing. Kenji is a top tier seller.');

-- ==========================================
-- 5. Seed Favorites & Follows
-- ==========================================
INSERT INTO public.favorites (user_id, listing_id) VALUES
  ('33333333-3333-3333-3333-333333333333', 'aaaa1111-1111-1111-1111-111111111111'), -- Buyer 3 favorited Daft Punk
  ('33333333-3333-3333-3333-333333333333', 'aaaa5555-1111-1111-1111-111111111111'), -- Buyer 3 favorited Kind of Blue
  ('44444444-4444-4444-4444-444444444444', 'aaaa2222-1111-1111-1111-111111111111'), -- Buyer 4 favorited Thriller
  ('44444444-4444-4444-4444-444444444444', 'aaaa1111-2222-1111-1111-111111111111'); -- Buyer 4 favorited Dark Side

INSERT INTO public.follows (follower_id, following_id) VALUES
  ('33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111'), -- Buyer 3 follows Marcus Records
  ('33333333-3333-3333-3333-333333333333', '55555555-5555-5555-5555-555555555555'), -- Buyer 3 follows Tokyo Groove
  ('44444444-4444-4444-4444-444444444444', '22222222-2222-2222-2222-222222222222'), -- Buyer 4 follows Sarah Spins
  ('11111111-1111-1111-1111-111111111111', '55555555-5555-5555-5555-555555555555'); -- Marcus Records follows Tokyo Groove
