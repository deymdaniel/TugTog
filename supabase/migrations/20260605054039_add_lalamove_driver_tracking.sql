-- Migration: Add shipping tracking columns for Lalamove Webhooks
-- Description: Adds driver assignment info and raw shipping status fields to the orders table.

ALTER TABLE public.orders ADD COLUMN shipping_driver_name TEXT;
ALTER TABLE public.orders ADD COLUMN shipping_driver_phone TEXT;
ALTER TABLE public.orders ADD COLUMN shipping_driver_plate TEXT;
ALTER TABLE public.orders ADD COLUMN shipping_status_raw TEXT;
