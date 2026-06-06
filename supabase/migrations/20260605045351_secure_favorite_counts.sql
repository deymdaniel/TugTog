-- 1. Add favorite_count to listings
ALTER TABLE public.listings ADD COLUMN favorite_count INTEGER DEFAULT 0 NOT NULL;

-- 2. Backfill favorite_count for existing listings securely
UPDATE public.listings l
SET favorite_count = (
  SELECT count(*) FROM public.favorites f WHERE f.listing_id = l.id
);

-- 3. Create a security definer function to update the count
CREATE OR REPLACE FUNCTION public.update_favorite_count()
RETURNS TRIGGER
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF (TG_OP = 'INSERT') THEN
    UPDATE public.listings
    SET favorite_count = favorite_count + 1
    WHERE id = NEW.listing_id;
    RETURN NEW;
  ELSIF (TG_OP = 'DELETE') THEN
    UPDATE public.listings
    SET favorite_count = favorite_count - 1
    WHERE id = OLD.listing_id;
    RETURN OLD;
  END IF;
  RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- 4. Attach the trigger to the favorites table
CREATE TRIGGER on_favorite_change
AFTER INSERT OR DELETE ON public.favorites
FOR EACH ROW
EXECUTE FUNCTION public.update_favorite_count();
