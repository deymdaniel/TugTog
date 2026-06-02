-- Migration: 20260602000003_add_include_sold_to_search
-- Description: Update search_listings function to accept an include_sold parameter and filter accordingly.

DROP FUNCTION IF EXISTS public.search_listings(TEXT, TEXT, TEXT, TEXT, INTEGER);

CREATE OR REPLACE FUNCTION public.search_listings(
    search_query TEXT,
    filter_media_type TEXT DEFAULT NULL,
    filter_genre TEXT DEFAULT NULL,
    filter_condition TEXT DEFAULT NULL,
    max_price_cents INTEGER DEFAULT NULL,
    include_sold BOOLEAN DEFAULT FALSE
)
RETURNS SETOF public.listings
LANGUAGE sql
SECURITY INVOKER
AS $$
    SELECT l.*
    FROM public.listings l
    WHERE 
        -- If no query is provided, skip text matching
        (search_query IS NULL OR search_query = '' OR 
         l.search_text ILIKE '%' || search_query || '%' OR
         similarity(l.search_text, search_query) > 0.1)
        
        -- Apply explicit filters if provided
        AND (filter_media_type IS NULL OR l.media_type = filter_media_type)
        
        -- Use ILIKE to match partial words inside the genre array (e.g. 'Metal' matches 'nu metal')
        AND (filter_genre IS NULL OR array_to_string(l.genre, ' ') ILIKE '%' || filter_genre || '%')
        
        AND (filter_condition IS NULL OR l.condition_grade = filter_condition)
        AND (max_price_cents IS NULL OR l.price_cents <= max_price_cents)
        
        -- Filter sold items unless include_sold is true
        AND (include_sold = TRUE OR l.is_sold = FALSE)
    ORDER BY 
        -- Rank by similarity first
        similarity(l.search_text, COALESCE(search_query, '')) DESC,
        -- Fallback to newest listings
        l.created_at DESC;
$$;
