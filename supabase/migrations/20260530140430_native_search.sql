-- 1. Enable the pg_trgm extension for fuzzy matching
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- 1.5 Create an immutable wrapper for array_to_string so we can use it in a generated column
CREATE OR REPLACE FUNCTION public.immutable_array_to_string(arr TEXT[], sep TEXT)
RETURNS TEXT
LANGUAGE sql IMMUTABLE
AS $$
    SELECT array_to_string(arr, sep);
$$;

-- 2. Add a generated column to index on
ALTER TABLE public.listings 
ADD COLUMN IF NOT EXISTS search_text TEXT GENERATED ALWAYS AS (
    COALESCE(title, '') || ' ' || 
    COALESCE(artist, '') || ' ' || 
    COALESCE(public.immutable_array_to_string(genre, ' '), '')
) STORED;

-- 3. Create a GIN index on the generated column to speed up text similarity and ILIKE queries
CREATE INDEX IF NOT EXISTS listings_search_text_trgm_idx 
ON public.listings USING gin (search_text gin_trgm_ops);

-- 4. Create the search RPC (Remote Procedure Call)
-- We use SECURITY INVOKER to ensure RLS policies are strictly enforced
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
        AND (filter_genre IS NULL OR filter_genre = ANY(l.genre))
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
