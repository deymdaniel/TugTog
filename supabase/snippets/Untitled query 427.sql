-- On-Demand Performance Seeding Script for local development
-- This script inserts a large number of realistic physical media listings (CDs/Vinyl)
-- linked to existing user/seller profiles in the database.
--
-- Usage:
-- 1. Execute in the Supabase Studio SQL Editor (http://localhost:54321)
-- 2. Or run via Supabase CLI: npx supabase db execute --file supabase/seed_performance.sql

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
    
    genres TEXT[][] := ARRAY[
        ARRAY['Rock', 'Pop'],
        ARRAY['Pop', 'Funk / Soul'],
        ARRAY['Electronic', 'Disco', 'Pop'],
        ARRAY['Rock', 'Progressive Rock'],
        ARRAY['Rock', 'Pop'],
        ARRAY['Jazz'],
        ARRAY['Hip Hop', 'Jazz'],
        ARRAY['Electronic', 'House'],
        ARRAY['Rock', 'Grunge'],
        ARRAY['Electronic', 'Hip Hop', 'Pop'],
        ARRAY['Rock', 'Hard Rock'],
        ARRAY['Jazz'],
        ARRAY['Hip Hop', 'Funk / Soul'],
        ARRAY['Rock', 'New Wave'],
        ARRAY['Electronic', 'Trip Hop'],
        ARRAY['Electronic', 'Trip Hop'],
        ARRAY['Rock', 'Pop'],
        ARRAY['Rock', 'Alternative'],
        ARRAY['Electronic', 'Pop'],
        ARRAY['Electronic', 'Trip Hop'],
        ARRAY['Electronic', 'House'],
        ARRAY['Electronic', 'House'],
        ARRAY['Electronic', 'Dubstep'],
        ARRAY['Electronic', 'Shoegaze'],
        ARRAY['Rock', 'Shoegaze']
    ];
    
    covers TEXT[] := ARRAY[
        'https://upload.wikimedia.org/wikipedia/en/4/42/Beatles_-_Abbey_Road.jpg',
        'https://upload.wikimedia.org/wikipedia/en/5/55/Michael_Jackson_-_Thriller.png',
        'https://upload.wikimedia.org/wikipedia/en/a/a7/Random_Access_Memories.jpg',
        'https://upload.wikimedia.org/wikipedia/en/3/3b/Dark_Side_of_the_Moon.png',
        'https://upload.wikimedia.org/wikipedia/en/f/fb/FMacRumours.PNG',
        'https://upload.wikimedia.org/wikipedia/en/9/9c/MilesDavisKindofBlue.jpg',
        'https://upload.wikimedia.org/wikipedia/en/f/f6/Kendrick_Lamar_-_To_Pimp_a_Butterfly.png',
        'https://upload.wikimedia.org/wikipedia/en/a/ae/Daft_Punk_-_Discovery.jpg',
        'https://upload.wikimedia.org/wikipedia/en/b/b7/NirvanaNevermindalbumcover.jpg',
        'https://upload.wikimedia.org/wikipedia/en/d/d1/Plasticbeach452.jpg',
        'https://upload.wikimedia.org/wikipedia/en/e/e8/ACDC_Back_in_Black.png',
        'https://upload.wikimedia.org/wikipedia/en/9/9a/John_Coltrane_-_A_Love_Supreme.jpg',
        'https://upload.wikimedia.org/wikipedia/en/0/0b/OutKast_-_Stankonia.JPG',
        'https://upload.wikimedia.org/wikipedia/en/7/70/Unknown_pleasures_cover.jpg',
        'https://upload.wikimedia.org/wikipedia/en/e/e9/Massive_Attack_-_Mezzanine.png',
        'https://upload.wikimedia.org/wikipedia/en/a/ad/MassiveAttackBlueLines.jpg',
        'https://upload.wikimedia.org/wikipedia/en/5/56/Beach_Boys_-_Pet_Sounds.jpg',
        'https://upload.wikimedia.org/wikipedia/en/f/fc/SmashingPumpkinsMellonCollieandtheInfiniteSadnessalbumcover.jpg',
        'https://upload.wikimedia.org/wikipedia/en/c/c5/Bjork_Post.png',
        'https://upload.wikimedia.org/wikipedia/en/a/ad/Portishead_-_Dummy.png',
        'https://upload.wikimedia.org/wikipedia/en/9/9f/Daftpunkhomework.jpg',
        'https://upload.wikimedia.org/wikipedia/en/4/4e/Justice-cross-album-cover.jpg',
        'https://upload.wikimedia.org/wikipedia/en/e/ec/Burial_-_Untrue.jpg',
        'https://upload.wikimedia.org/wikipedia/en/a/a2/Sweet_Trip_Velocity_Design_Comfort.jpg',
        'https://upload.wikimedia.org/wikipedia/en/5/5e/My_Bloody_Valentine_-_Loveless.png'
    ];
    
    media_types TEXT[] := ARRAY['CD', 'Vinyl'];
    condition_grades TEXT[] := ARRAY['Mint (M)', 'Near Mint (NM)', 'Very Good Plus (VG+)', 'Very Good (VG)', 'Good (G)', 'Fair (F)', 'Poor (P)'];
    grading_methods TEXT[] := ARRAY['Play-Tested', 'Visual Grade Only'];
    
    -- Seeding Configuration
    num_listings INTEGER := 1000;
    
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
            genres[rand_idx],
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
