-- Migration: 20260603000000_security_audit_fixes
-- Description: Security fixes for issues discovered during the security audit

-- 1. Fix get_profile_stats (High: Prevent search_path hijack)
ALTER FUNCTION public.get_profile_stats(UUID) SET search_path = '';

-- 2. Enforce order status transitions and protect financial fields (High: Prevent financial manipulation)
CREATE OR REPLACE FUNCTION public.check_order_status_transition()
RETURNS TRIGGER AS $$
BEGIN
    -- Only allow specific transitions based on the user's role in the order
    IF auth.role() = 'authenticated' AND NOT (auth.jwt()->>'role' = 'admin') THEN
        IF auth.uid() = OLD.buyer_id THEN
            -- Buyers can only confirm delivery
            IF NOT (OLD.status = 'shipped' AND NEW.status = 'delivered') THEN
                IF NEW.status IS DISTINCT FROM OLD.status THEN
                    RAISE EXCEPTION 'Buyers can only confirm delivery of shipped orders.';
                END IF;
            END IF;
        ELSIF auth.uid() = OLD.seller_id THEN
            -- Sellers can only mark as shipped
            IF NOT (OLD.status = 'paid_escrow' AND NEW.status = 'shipped') THEN
                IF NEW.status IS DISTINCT FROM OLD.status THEN
                    RAISE EXCEPTION 'Sellers can only mark paid orders as shipped.';
                END IF;
            END IF;
        END IF;
        
        -- Prevent modification of financial fields
        IF NEW.total_price_cents IS DISTINCT FROM OLD.total_price_cents OR
           NEW.platform_fee_cents IS DISTINCT FROM OLD.platform_fee_cents OR
           NEW.shipping_fee_cents IS DISTINCT FROM OLD.shipping_fee_cents THEN
            RAISE EXCEPTION 'Financial fields cannot be modified directly.';
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';

DROP TRIGGER IF EXISTS enforce_order_status_transition ON public.orders;
CREATE TRIGGER enforce_order_status_transition
BEFORE UPDATE ON public.orders
FOR EACH ROW
EXECUTE FUNCTION public.check_order_status_transition();

-- 3. Restrict disputes UPDATE policy (High: Prevent evidence tampering)
DROP POLICY IF EXISTS "Involved users can update disputes" ON public.disputes;
-- No client-side UPDATE policy is re-created, meaning only service_role/admin can update disputes

-- 4. Harden disputes storage policy (Medium: Missing MIME restriction)
DROP POLICY IF EXISTS "Users can upload dispute videos for their orders" ON storage.objects;
CREATE POLICY "Users can upload dispute videos for their orders"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'disputes'
    AND (LOWER(storage.extension(name)) IN ('mp4', 'mov', 'webm'))
    AND EXISTS (
      SELECT 1 FROM public.orders
      WHERE orders.id::text = (storage.foldername(name))[1]
      AND (orders.buyer_id = auth.uid() OR orders.seller_id = auth.uid())
    )
  );
