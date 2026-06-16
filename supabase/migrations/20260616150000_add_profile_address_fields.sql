-- ROLLBACK: ALTER TABLE public.profiles DROP COLUMN IF EXISTS shipping_address; ALTER TABLE public.profiles DROP COLUMN IF EXISTS phone;
-- Description: Add shipping_address and phone columns to public.profiles

ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS shipping_address JSONB;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS phone TEXT;
