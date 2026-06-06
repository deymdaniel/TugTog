-- Migration: Fix Buyer Order Status Transition

CREATE OR REPLACE FUNCTION public.check_order_status_transition()
RETURNS TRIGGER AS $$
BEGIN
    -- Only allow specific transitions based on the user's role in the order
    IF auth.role() = 'authenticated' AND NOT (auth.jwt()->>'role' = 'admin') THEN
        IF auth.uid() = OLD.buyer_id THEN
            -- Buyers can confirm delivery OR mark as completed (from shipped or delivered)
            IF NOT ((OLD.status = 'shipped' AND NEW.status IN ('delivered', 'completed')) OR 
                    (OLD.status = 'delivered' AND NEW.status = 'completed')) THEN
                IF NEW.status IS DISTINCT FROM OLD.status THEN
                    RAISE EXCEPTION 'Buyers can only mark orders as delivered or completed.';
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
