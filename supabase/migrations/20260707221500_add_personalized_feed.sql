-- Migration: 20260707221500_add_personalized_feed
-- Description: Create get_personalized_feed RPC function for weighted scoring algorithm on homepage

CREATE OR REPLACE FUNCTION public.get_personalized_feed(
    filter_media_type TEXT DEFAULT 'All'
)
RETURNS SETOF public.listings
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID;
BEGIN
    -- Securely extract the authenticated user's ID
    v_user_id := auth.uid();

    RETURN QUERY
    SELECT l.*
    FROM public.listings l
    INNER JOIN public.profiles p ON l.seller_id = p.id
    WHERE l.is_sold = FALSE
      AND (l.locked_until IS NULL OR l.locked_until < pg_catalog.now())
      -- Active sellers only (active in the last 30 days)
      AND p.last_seen_at >= (pg_catalog.now() - INTERVAL '30 days')
      -- Apply media type filter
      AND (filter_media_type = 'All' OR l.media_type = filter_media_type)
    ORDER BY
      (
        -- 1. Followed Sellers Boost (Weight: 5.0)
        CASE
          WHEN v_user_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM public.follows f
            WHERE f.follower_id = v_user_id AND f.following_id = l.seller_id
          ) THEN 5.0
          ELSE 0.0
        END +

        -- 2. Genre Preference Boost (Weight: 3.0)
        -- Matches if any of listing's genres matches user's saved searches of type 'genre'
        CASE
          WHEN v_user_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM public.saved_searches s
            WHERE s.user_id = v_user_id 
              AND s.search_type = 'genre' 
              AND s.search_query = ANY(l.genre)
          ) THEN 3.0
          ELSE 0.0
        END +

        -- 3. Search Keyword Boost (Weight: 2.0)
        -- Matches if any of user's saved search keywords match listing title or artist
        CASE
          WHEN v_user_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM public.saved_searches s
            WHERE s.user_id = v_user_id 
              AND s.search_type = 'search' 
              AND (
                l.title ILIKE '%' || s.search_query || '%' OR
                l.artist ILIKE '%' || s.search_query || '%'
              )
          ) THEN 2.0
          ELSE 0.0
        END +

        -- 4. Popularity (Favorites) Boost (Up to 2.0)
        -- 0.1 per favorite, capped at 2.0
        LEAST(2.0, COALESCE(l.favorite_count, 0) * 0.1) +

        -- 5. Recency Boost (Max: 10.0, decays based on days since created_at)
        -- Age is calculated in days. Age = 0 -> boost = 10.0. Age = 1 -> boost = 5.0. Age = 3 -> boost = 2.5.
        (10.0 / (1.0 + EXTRACT(EPOCH FROM (pg_catalog.now() - l.created_at)) / 86400.0))
      ) DESC,
      l.created_at DESC;
END;
$$;
