-- Migration: 20260707212600_rename_favorite_crates
-- Description: Rename favorite_crates table to saved_searches and clean up crate digging terminology

-- 1. Rename favorite_crates to saved_searches
ALTER TABLE public.favorite_crates RENAME TO saved_searches;

-- 2. Rename columns
ALTER TABLE public.saved_searches RENAME COLUMN crate_type TO search_type;
ALTER TABLE public.saved_searches RENAME COLUMN crate_value TO search_query;

-- 3. Update search_type check constraint
ALTER TABLE public.saved_searches DROP CONSTRAINT IF EXISTS favorite_crates_crate_type_check;
ALTER TABLE public.saved_searches ADD CONSTRAINT saved_searches_search_type_check CHECK (search_type IN ('genre', 'search'));

-- 4. Update unique constraint
ALTER TABLE public.saved_searches DROP CONSTRAINT IF EXISTS favorite_crates_user_id_crate_type_crate_value_key;
ALTER TABLE public.saved_searches ADD CONSTRAINT saved_searches_user_id_search_type_search_query_key UNIQUE(user_id, search_type, search_query);

-- 5. Rename trigger function and trigger
DROP TRIGGER IF EXISTS enforce_max_user_crates ON public.saved_searches;
DROP FUNCTION IF EXISTS public.check_max_user_crates();

CREATE OR REPLACE FUNCTION public.check_max_user_saved_searches()
RETURNS TRIGGER AS $$
BEGIN
    IF (
        SELECT COUNT(*)
        FROM public.saved_searches
        WHERE user_id = NEW.user_id
    ) >= 3 THEN
        RAISE EXCEPTION 'A user can have at most 3 saved searches.';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';

CREATE TRIGGER enforce_max_user_saved_searches
  BEFORE INSERT ON public.saved_searches
  FOR EACH ROW EXECUTE FUNCTION public.check_max_user_saved_searches();

-- 6. Recreate RLS Policies with new names and mappings
DROP POLICY IF EXISTS "Users can view own favorite crates" ON public.saved_searches;
DROP POLICY IF EXISTS "Users can create own favorite crates" ON public.saved_searches;
DROP POLICY IF EXISTS "Users can delete own favorite crates" ON public.saved_searches;

CREATE POLICY "Users can view own saved searches"
  ON public.saved_searches FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

CREATE POLICY "Users can create own saved searches"
  ON public.saved_searches FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete own saved searches"
  ON public.saved_searches FOR DELETE
  TO authenticated
  USING (auth.uid() = user_id);
