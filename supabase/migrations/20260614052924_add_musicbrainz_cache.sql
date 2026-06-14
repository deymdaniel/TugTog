-- ROLLBACK INSTRUCTIONS
-- DROP TRIGGER IF EXISTS trigger_sanitize_musicbrainz_text ON public.musicbrainz_cache;
-- DROP FUNCTION IF EXISTS public.sanitize_musicbrainz_text();
-- DROP TABLE IF EXISTS public.musicbrainz_cache CASCADE;

-- Create the musicbrainz_cache table
CREATE TABLE public.musicbrainz_cache (
    barcode TEXT PRIMARY KEY,
    musicbrainz_id UUID,
    title TEXT NOT NULL,
    artist TEXT NOT NULL,
    format TEXT,
    cover_image TEXT,
    discovered_by UUID NOT NULL REFERENCES auth.users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Enable RLS
ALTER TABLE public.musicbrainz_cache ENABLE ROW LEVEL SECURITY;

-- Policy: Anyone can read the cache
CREATE POLICY "Public can view musicbrainz cache"
    ON public.musicbrainz_cache
    FOR SELECT
    USING (true);

-- Policy: Only authenticated users can insert, and they must stamp their own ID
CREATE POLICY "Authenticated users can insert into cache"
    ON public.musicbrainz_cache
    FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = discovered_by);

-- Create a trigger function to sanitize text fields to prevent XSS
CREATE OR REPLACE FUNCTION public.sanitize_musicbrainz_text()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    -- Strip basic HTML tags from user-submitted metadata
    NEW.title = regexp_replace(NEW.title, '<[^>]*>', '', 'g');
    NEW.artist = regexp_replace(NEW.artist, '<[^>]*>', '', 'g');
    
    IF NEW.format IS NOT NULL THEN
        NEW.format = regexp_replace(NEW.format, '<[^>]*>', '', 'g');
    END IF;

    IF NEW.cover_image IS NOT NULL THEN
        -- Basic check to ensure it's a valid URL or null
        IF NEW.cover_image !~ '^https?://' THEN
            NEW.cover_image = NULL;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trigger_sanitize_musicbrainz_text
    BEFORE INSERT ON public.musicbrainz_cache
    FOR EACH ROW
    EXECUTE FUNCTION public.sanitize_musicbrainz_text();
