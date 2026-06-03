-- Migration: 20260604000000_add_trending_listings_rpc
-- Description: Create favorite_crates table and get_trending_listings RPC

-- 1. Create favorite_crates table
CREATE TABLE public.favorite_crates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  crate_type TEXT NOT NULL CHECK (crate_type IN ('genre', 'search')),
  crate_value TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  UNIQUE(user_id, crate_type, crate_value)
);

-- 2. Enable RLS on favorite_crates
ALTER TABLE public.favorite_crates ENABLE ROW LEVEL SECURITY;

-- 3. Create RLS Policies for favorite_crates
CREATE POLICY "Users can view own favorite crates"
  ON public.favorite_crates FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

CREATE POLICY "Users can create own favorite crates"
  ON public.favorite_crates FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete own favorite crates"
  ON public.favorite_crates FOR DELETE
  TO authenticated
  USING (auth.uid() = user_id);

-- 4. Create trigger to enforce max 3 crates per user
CREATE OR REPLACE FUNCTION public.check_max_user_crates()
RETURNS TRIGGER AS $$
BEGIN
    IF (
        SELECT COUNT(*)
        FROM public.favorite_crates
        WHERE user_id = NEW.user_id
    ) >= 3 THEN
        RAISE EXCEPTION 'A user can have at most 3 favorite crates.';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';

CREATE TRIGGER enforce_max_user_crates
  BEFORE INSERT ON public.favorite_crates
  FOR EACH ROW EXECUTE FUNCTION public.check_max_user_crates();

-- 5. Create get_trending_listings RPC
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
    AND (l.locked_until IS NULL OR l.locked_until < pg_catalog.now())
  GROUP BY l.id
  ORDER BY COUNT(f.id) DESC, l.created_at DESC
  LIMIT 10;
END;
$$;
