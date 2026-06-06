-- Add public.listings to the Supabase Realtime publication
-- This enables clients to listen to real-time changes on listings (e.g. price drops)
ALTER PUBLICATION supabase_realtime ADD TABLE public.listings;
