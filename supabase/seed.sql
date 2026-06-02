-- Seed script for local development

-- Create two mock users in auth.users
-- This will automatically trigger the 'handle_new_user' function to create public.profiles
INSERT INTO auth.users (
  id, 
  instance_id, 
  aud, 
  role, 
  email, 
  encrypted_password, 
  email_confirmed_at, 
  last_sign_in_at, 
  raw_app_meta_data, 
  raw_user_meta_data, 
  created_at, 
  updated_at,
  is_sso_user
) VALUES
  (
    '11111111-1111-1111-1111-111111111111', 
    '00000000-0000-0000-0000-000000000000', 
    'authenticated', 
    'authenticated', 
    'seller1@test.com', 
    crypt('password123', gen_salt('bf')), 
    now(), 
    now(), 
    '{"provider":"email","providers":["email"]}', 
    '{"username":"vinyl_junkie","full_name":"John Doe","avatar_url":"https://i.pravatar.cc/150?u=seller1"}', 
    now(), 
    now(),
    false
  ),
  (
    '22222222-2222-2222-2222-222222222222', 
    '00000000-0000-0000-0000-000000000000', 
    'authenticated', 
    'authenticated', 
    'seller2@test.com', 
    crypt('password123', gen_salt('bf')), 
    now(), 
    now(), 
    '{"provider":"email","providers":["email"]}', 
    '{"username":"cd_master","full_name":"Jane Smith","avatar_url":"https://i.pravatar.cc/150?u=seller2"}', 
    now(), 
    now(),
    false
  );

-- Update the profiles with some custom roles if needed
UPDATE public.profiles SET role = 'seller_pro' WHERE id = '11111111-1111-1111-1111-111111111111';

-- Seed Listings
INSERT INTO public.listings (
  seller_id, 
  title, 
  artist, 
  media_type, 
  release_year, 
  genre, 
  condition_grade, 
  grading_method, 
  price_cents, 
  quantity, 
  cover_art_url, 
  is_staff_pick, 
  notes
) VALUES
  (
    '11111111-1111-1111-1111-111111111111',
    'Nevermind',
    'Nirvana',
    'Vinyl',
    1991,
    ARRAY['Rock', 'Alternative'],
    'Very Good Plus (VG+)',
    'Visual Grade Only',
    350000, -- 3500.00 PHP
    1,
    'https://images.unsplash.com/photo-1511671782779-c97d3d27a1d4?q=80&w=600&auto=format&fit=crop',
    true,
    'Slight shelf wear on the corners, but the record itself plays perfectly.'
  ),
  (
    '11111111-1111-1111-1111-111111111111',
    'Abbey Road',
    'The Beatles',
    'Vinyl',
    1969,
    ARRAY['Rock', 'Pop'],
    'Near Mint (NM)',
    'Play-Tested',
    450000,
    1,
    'https://images.unsplash.com/photo-1539635278303-d4002c07eae3?q=80&w=600&auto=format&fit=crop',
    true,
    'Pristine condition. Remastered 180g pressing.'
  ),
  (
    '11111111-1111-1111-1111-111111111111',
    'Thriller',
    'Michael Jackson',
    'Vinyl',
    1982,
    ARRAY['Pop', 'R&B / Soul'],
    'Very Good (VG)',
    'Visual Grade Only',
    250000,
    1,
    'https://images.unsplash.com/photo-1514525253161-7a46d19cd819?q=80&w=600&auto=format&fit=crop',
    false,
    'Original 1982 pressing. Gatefold sleeve has some creases.'
  ),
  (
    '22222222-2222-2222-2222-222222222222',
    'Currents',
    'Tame Impala',
    'CD',
    2015,
    ARRAY['Rock', 'Electronic', 'Alternative'],
    'Mint (M)',
    'Visual Grade Only',
    120000,
    3,
    'https://images.unsplash.com/photo-1603048588665-791ca8aea617?q=80&w=600&auto=format&fit=crop',
    false,
    'Sealed brand new.'
  ),
  (
    '22222222-2222-2222-2222-222222222222',
    'To Pimp A Butterfly',
    'Kendrick Lamar',
    'CD',
    2015,
    ARRAY['Hip Hop'],
    'Very Good Plus (VG+)',
    'Play-Tested',
    150000,
    1,
    'https://images.unsplash.com/photo-1508700115892-45ecd05ae2ad?q=80&w=600&auto=format&fit=crop',
    true,
    'Includes the booklet. No scratches on disc.'
  ),
  (
    '22222222-2222-2222-2222-222222222222',
    'Random Access Memories',
    'Daft Punk',
    'Vinyl',
    2013,
    ARRAY['Electronic', 'Pop', 'Disco'],
    'Mint (M)',
    'Visual Grade Only',
    500000,
    1,
    'https://images.unsplash.com/photo-1470225620780-dba8ba36b745?q=80&w=600&auto=format&fit=crop',
    true,
    'Brand new, sealed 180g double vinyl.'
  ),
  (
    '22222222-2222-2222-2222-222222222222',
    'Rumours',
    'Fleetwood Mac',
    'Vinyl',
    1977,
    ARRAY['Rock', 'Pop'],
    'Good (G)',
    'Play-Tested',
    180000,
    1,
    'https://images.unsplash.com/photo-1506157786151-b8491531f063?q=80&w=600&auto=format&fit=crop',
    false,
    'Has some surface noise and pops, but doesn''t skip. Great starter copy.'
  );
