-- Migration: Add shipping tracking columns for Lalamove
-- Description: Stores the Lalamove live tracking URL and internal order ID.

ALTER TABLE public.orders ADD COLUMN shipping_share_url TEXT;
ALTER TABLE public.orders ADD COLUMN shipping_provider_order_id TEXT;
