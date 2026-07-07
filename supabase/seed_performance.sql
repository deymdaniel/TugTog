-- On-Demand Performance Seeding Script for local development
-- This script inserts a large number of realistic physical media listings (CDs/Vinyl)
-- linked to existing user/seller profiles in the database.
--
-- Usage:
-- 1. Execute in the Supabase Studio SQL Editor (http://localhost:54321)
-- 2. Or run via Supabase CLI: npx supabase db query --file supabase/seed_performance.sql

DO $$
DECLARE
    seller_ids UUID[];
    
    -- Album metadata lists for realistic seeding
    titles TEXT[] := ARRAY[
        'Abbey Road', 'Thriller', 'Random Access Memories', 'The Dark Side Of The Moon',
        'Rumours', 'Kind Of Blue', 'To Pimp A Butterfly', 'Discovery', 'Nevermind',
        'Plastic Beach', 'Back In Black', 'A Love Supreme', 'Stankonia', 'Unknown Pleasures',
        'Mezzanine', 'Blue Lines', 'Pet Sounds', 'Mellon Collie and the Infinite Sadness',
        'Post', 'Dummy', 'Homework', 'Cross', 'Untrue', 'Velocity : Design : Comfort',
        'Loveless'
    ];
    
    artists TEXT[] := ARRAY[
        'The Beatles', 'Michael Jackson', 'Daft Punk', 'Pink Floyd', 'Fleetwood Mac',
        'Miles Davis', 'Kendrick Lamar', 'Daft Punk', 'Nirvana', 'Gorillaz', 'AC/DC',
        'John Coltrane', 'Outkast', 'Joy Division', 'Massive Attack', 'Massive Attack',
        'The Beach Boys', 'The Smashing Pumpkins', 'Björk', 'Portishead', 'Daft Punk',
        'Justice', 'Burial', 'Sweet Trip', 'My Bloody Valentine'
    ];
    
    genres_raw TEXT[] := ARRAY[
        'Rock,Pop',
        'Pop,Funk / Soul',
        'Electronic,Disco,Pop',
        'Rock,Progressive Rock',
        'Rock,Pop',
        'Jazz',
        'Hip Hop,Jazz',
        'Electronic,House',
        'Rock,Grunge',
        'Electronic,Hip Hop,Pop',
        'Rock,Hard Rock',
        'Jazz',
        'Hip Hop,Funk / Soul',
        'Rock,New Wave',
        'Electronic,Trip Hop',
        'Electronic,Trip Hop',
        'Rock,Pop',
        'Rock,Alternative',
        'Electronic,Pop',
        'Electronic,Trip Hop',
        'Electronic,House',
        'Electronic,House',
        'Electronic,Dubstep',
        'Electronic,Shoegaze',
        'Rock,Shoegaze'
    ];
    
    covers TEXT[] := ARRAY[
        'https://coverartarchive.org/release-group/9162580e-5df4-32de-80cc-f45a8d8a9b1d/front', -- Abbey Road
        'https://coverartarchive.org/release-group/f32fab67-77dd-3937-addc-9062e28e4c37/front', -- Thriller
        'https://coverartarchive.org/release-group/aa997ea0-2936-40bd-884d-3af8a0e064dc/front', -- Random Access Memories
        'https://coverartarchive.org/release-group/f5093c06-23e3-404f-aeaa-40f72885ee3a/front', -- The Dark Side Of The Moon
        'https://coverartarchive.org/release-group/416bb5e5-c7d1-3977-8fd7-7c9daf6c2be6/front', -- Rumours
        'https://coverartarchive.org/release-group/8e8a594f-2175-38c7-a871-abb68ec363e7/front', -- Kind Of Blue
        'https://coverartarchive.org/release-group/d9103c72-3807-4378-9ce7-b6f3e8fdd547/front', -- To Pimp A Butterfly
        'https://coverartarchive.org/release-group/48117b90-a16e-34ca-a514-19c702df1158/front', -- Discovery
        'https://coverartarchive.org/release-group/1b022e01-4da6-387b-8658-8678046e4cef/front', -- Nevermind
        'https://coverartarchive.org/release-group/5a676824-18cd-4f7f-89f0-df21623e2042/front', -- Plastic Beach
        'https://coverartarchive.org/release-group/d3bc1a64-7561-3787-b680-0003aa50f8f1/front', -- Back In Black
        'https://coverartarchive.org/release-group/77cf47ba-58cd-3f3d-a5f9-79bf89860421/front', -- A Love Supreme
        'https://coverartarchive.org/release-group/00d2cd53-21c9-3738-b683-56847b7b0040/front', -- Stankonia
        'https://coverartarchive.org/release-group/42352def-1aab-3000-b548-895ebd869cb6/front', -- Unknown Pleasures
        'https://coverartarchive.org/release-group/6f9f6899-c0d3-311d-ae87-a10ae6bc53a9/front', -- Mezzanine
        'https://coverartarchive.org/release-group/8b6f133a-2fdf-3cc2-b84d-1c889adc0939/front', -- Blue Lines
        'https://coverartarchive.org/release-group/fdd96703-7b21-365e-bdea-38029fbeb84e/front', -- Pet Sounds
        'https://coverartarchive.org/release-group/1af599c9-0b44-3a5a-a06b-39e8db6b2b4e/front', -- Mellon Collie and the Infinite Sadness
        'https://coverartarchive.org/release-group/b2a6e057-087d-3ae5-a6e5-7f5fa39808ff/front', -- Post
        'https://coverartarchive.org/release-group/48140466-cff6-3222-bd55-63c27e43190d/front', -- Dummy
        'https://coverartarchive.org/release-group/00054665-89fa-33d5-a8f0-1728ea8c32c3/front', -- Homework
        'https://coverartarchive.org/release-group/2fedcb2d-c224-3a34-b9bc-d8f8e9bea4c4/front', -- Cross
        'https://coverartarchive.org/release-group/fddedc4f-7a2e-3d7d-9ec5-1705c416f3f4/front', -- Untrue
        'https://coverartarchive.org/release-group/a2262a54-b93a-3711-a868-32939624fef5/front', -- Velocity : Design : Comfort
        'https://coverartarchive.org/release-group/cb76227e-3ac0-3002-9a10-615a5b73cc59/front'  -- Loveless
    ];
    
    media_types TEXT[] := ARRAY['CD', 'Vinyl'];
    condition_grades TEXT[] := ARRAY['Mint (M)', 'Near Mint (NM)', 'Very Good Plus (VG+)', 'Very Good (VG)', 'Good (G)', 'Fair (F)', 'Poor (P)'];
    grading_methods TEXT[] := ARRAY['Play-Tested', 'Visual Grade Only'];
    
    -- Seeding Configuration
    num_listings INTEGER := 100000;
    
    -- Loop variables
    i INTEGER;
    rand_idx INTEGER;
    seller_uuid UUID;
    
    seeded_count INTEGER := 0;
BEGIN
    -- 1. Verify profiles exist to satisfy FK constraints
    SELECT ARRAY(SELECT id FROM public.profiles) INTO seller_ids;
    
    IF cardinality(seller_ids) = 0 THEN
        RAISE EXCEPTION 'No profiles found in database. Please run standard seeding (seed.sql) first.';
    END IF;

    RAISE NOTICE 'Starting performance seeding of % listings...', num_listings;

    -- 2. Insert mock listings
    FOR i IN 1..num_listings LOOP
        -- Select random metadata template (1 to 25)
        rand_idx := floor(random() * 25) + 1;
        
        -- Select random seller from active profiles
        seller_uuid := seller_ids[floor(random() * cardinality(seller_ids)) + 1];
        
        INSERT INTO public.listings (
            id,
            seller_id,
            title,
            artist,
            media_type,
            release_year,
            genre,
            barcode,
            condition_grade,
            grading_method,
            price_cents,
            quantity,
            cover_art_url,
            is_sold,
            is_staff_pick,
            notes,
            created_at,
            updated_at
        ) VALUES (
            gen_random_uuid(),
            seller_uuid,
            titles[rand_idx] || ' (Pressing #' || i || ')',
            artists[rand_idx],
            media_types[floor(random() * 2) + 1],
            1960 + floor(random() * 65)::integer, -- Years 1960 - 2025
            string_to_array(genres_raw[rand_idx], ','),
            lpad(floor(random() * 1000000000000)::text, 12, '0'), -- Random 12-digit barcode
            condition_grades[floor(random() * 7) + 1],
            grading_methods[floor(random() * 2) + 1],
            35000 + floor(random() * 850000)::integer, -- Price ₱350 to ₱8,850 (in cents)
            1,
            covers[rand_idx],
            false, -- Active listing
            (random() < 0.08), -- ~8% staff picks
            'Automated performance test seed item. Simulated copy of ' || titles[rand_idx] || ' by ' || artists[rand_idx] || '. Guaranteed play quality grade.',
            now() - (random() * interval '60 days'), -- Created within last 60 days
            now()
        );
        seeded_count := seeded_count + 1;
    END LOOP;

    RAISE NOTICE 'Successfully seeded % performance listings.', seeded_count;
END $$;
