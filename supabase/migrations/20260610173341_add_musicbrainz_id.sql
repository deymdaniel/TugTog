-- Rollback:
-- ALTER TABLE public.listings DROP COLUMN IF EXISTS musicbrainz_id;

ALTER TABLE public.listings 
ADD COLUMN IF NOT EXISTS musicbrainz_id UUID;
