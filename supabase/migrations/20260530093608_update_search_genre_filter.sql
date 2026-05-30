-- Update the search_listings RPC to use ILIKE for partial array matching on the genre filter
-- This allows "Metal" to match "nu metal" or "Heavy Metal" within the genre array elements.

CREATE OR REPLACE FUNCTION public.search_listings(
    search_query TEXT,
    filter_media_type TEXT DEFAULT NULL,
    filter_genre TEXT DEFAULT NULL,
    filter_condition TEXT DEFAULT NULL,
    max_price_cents INTEGER DEFAULT NULL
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
        
        -- UPDATED: Use ILIKE to match partial words inside the genre array (e.g. 'Metal' matches 'nu metal')
        AND (filter_genre IS NULL OR array_to_string(l.genre, ' ') ILIKE '%' || filter_genre || '%')
        
        AND (filter_condition IS NULL OR l.condition_grade = filter_condition)
        AND (max_price_cents IS NULL OR l.price_cents <= max_price_cents)
        
        -- Always filter out sold items for the search feed
        AND l.is_sold = false
    ORDER BY 
        -- Rank by similarity first
        similarity(l.search_text, COALESCE(search_query, '')) DESC,
        -- Fallback to newest listings
        l.created_at DESC;
$$;
