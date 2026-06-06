-- Update get_trending_listings to NOT filter out locked_until items
CREATE OR REPLACE FUNCTION public.get_trending_listings()
RETURNS SETOF public.listings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  RETURN QUERY
  SELECT l.*
  FROM public.listings l
  LEFT JOIN public.favorites f ON f.listing_id = l.id
  WHERE l.is_sold = FALSE
  GROUP BY l.id
  ORDER BY COUNT(f.id) DESC, l.created_at DESC
  LIMIT 10;
END;
$$;
