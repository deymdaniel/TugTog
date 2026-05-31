-- Migration: 20260531000000_security_remediation
-- Description: Applies security fixes from the Vibe Security Audit v2

-- 1. Fix rpc_complete_escrow_payment (Critical: Prevent arbitrary public execution)
REVOKE EXECUTE ON FUNCTION public.rpc_complete_escrow_payment(UUID, TEXT) FROM public, anon, authenticated;
-- Only service_role (Edge Functions) should execute this.
GRANT EXECUTE ON FUNCTION public.rpc_complete_escrow_payment(UUID, TEXT) TO service_role;

-- 2. Drop dev_upgrade_user_to_pro (Critical: Scrapped/Dangerous)
DROP FUNCTION IF EXISTS public.dev_upgrade_user_to_pro(UUID);

-- 3. Drop check_spine_scan_limit (Critical: Scrapped OCR)
DROP FUNCTION IF EXISTS public.check_spine_scan_limit(UUID);

-- 4. Fix search_path for all SECURITY DEFINER functions (High: Prevent search_path hijack)
ALTER FUNCTION public.check_profile_role_update() SET search_path = '';
ALTER FUNCTION public.handle_new_user() SET search_path = '';
ALTER FUNCTION public.rpc_complete_escrow_payment(UUID, TEXT) SET search_path = '';

-- 5. Fix cached_releases public INSERT (High: Prevent cache poisoning)
DROP POLICY IF EXISTS "Allow authenticated insert of cached releases" ON public.cached_releases;
CREATE POLICY "Allow service_role insert of cached releases"
  ON public.cached_releases FOR INSERT
  TO service_role
  WITH CHECK (true);

-- 6. Enforce restricted fields on listings (High: Prevent seller manipulation)
CREATE OR REPLACE FUNCTION public.check_listing_restricted_fields()
RETURNS TRIGGER AS $$
BEGIN
    IF auth.role() = 'authenticated' AND NOT (auth.jwt()->>'role' = 'admin') THEN
        IF NEW.is_staff_pick IS DISTINCT FROM OLD.is_staff_pick OR
           NEW.is_sold IS DISTINCT FROM OLD.is_sold OR
           NEW.locked_until IS DISTINCT FROM OLD.locked_until OR
           NEW.order_id IS DISTINCT FROM OLD.order_id THEN
            RAISE EXCEPTION 'You are not authorized to update restricted listing fields.';
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';

CREATE TRIGGER enforce_listing_restricted_fields
BEFORE UPDATE ON public.listings
FOR EACH ROW
EXECUTE FUNCTION public.check_listing_restricted_fields();

-- 7. Enforce dispute status transitions (High: Prevent arbitrary resolution)
CREATE OR REPLACE FUNCTION public.check_dispute_status_transition()
RETURNS TRIGGER AS $$
BEGIN
    IF auth.role() = 'authenticated' AND NOT (auth.jwt()->>'role' = 'admin') THEN
        -- Buyers and Sellers cannot resolve disputes arbitrarily
        IF NEW.status IN ('resolved_buyer_refunded', 'resolved_seller_paid') AND 
           OLD.status NOT IN ('resolved_buyer_refunded', 'resolved_seller_paid') THEN
            RAISE EXCEPTION 'Only administrators can resolve disputes.';
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';

CREATE TRIGGER enforce_dispute_status_transition
BEFORE UPDATE ON public.disputes
FOR EACH ROW
EXECUTE FUNCTION public.check_dispute_status_transition();

-- 8. Harden listing_images upload policy (Medium: Prevent arbitrary file uploads)
DROP POLICY IF EXISTS "Authenticated users can upload listing images" ON storage.objects;
CREATE POLICY "Authenticated users can upload listing images"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (
    bucket_id = 'listing_images'
    -- Ensure they are uploading to their own folder path
    AND (storage.foldername(name))[1] = auth.uid()::TEXT
    -- Ensure file extension is an image
    AND (LOWER(storage.extension(name)) IN ('jpg', 'jpeg', 'png', 'webp'))
);

-- Note: We are keeping 'Public Access for listing images' as is because
-- bucket public read is intentional for marketplace cover arts.
