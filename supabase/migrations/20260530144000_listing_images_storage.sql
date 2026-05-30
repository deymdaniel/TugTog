-- Insert the bucket
INSERT INTO storage.buckets (id, name, public)
VALUES ('listing_images', 'listing_images', true)
ON CONFLICT (id) DO NOTHING;

-- Set up Row Level Security (RLS) policies for the bucket
-- Note: storage.objects table has RLS enabled by default in Supabase

-- Policy 1: Anyone can read public listing images
CREATE POLICY "Public Access for listing images"
ON storage.objects FOR SELECT
USING (bucket_id = 'listing_images');

-- Policy 2: Authenticated users can upload images
CREATE POLICY "Authenticated users can upload listing images"
ON storage.objects FOR INSERT
WITH CHECK (
    bucket_id = 'listing_images' 
    AND auth.role() = 'authenticated'
);

-- Policy 3: Users can update their own images
CREATE POLICY "Users can update their own listing images"
ON storage.objects FOR UPDATE
USING (
    bucket_id = 'listing_images' 
    AND auth.uid() = owner
);

-- Policy 4: Users can delete their own images
CREATE POLICY "Users can delete their own listing images"
ON storage.objects FOR DELETE
USING (
    bucket_id = 'listing_images' 
    AND auth.uid() = owner
);
