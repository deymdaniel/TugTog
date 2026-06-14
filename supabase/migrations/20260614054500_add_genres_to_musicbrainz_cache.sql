-- Add genres array to the cache table
ALTER TABLE musicbrainz_cache
ADD COLUMN IF NOT EXISTS genres text[];
