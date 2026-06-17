-- ROLLBACK: DROP FUNCTION IF EXISTS public.rpc_abandon_escrow_payment_v2(UUID);
-- Description: Create versioned rpc_abandon_escrow_payment_v2 without the buggy escrow_ledger insert

CREATE OR REPLACE FUNCTION public.rpc_abandon_escrow_payment_v2(p_order_id UUID)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
SET statement_timeout = '10s'
AS $$
DECLARE
    v_order RECORD;
BEGIN
    -- 1. Check if order exists and is pending
    SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Order not found';
    END IF;

    -- Security Check: Only the buyer or service_role can abandon
    IF auth.role() = 'authenticated' AND v_order.buyer_id != auth.uid() THEN
        RAISE EXCEPTION 'Unauthorized: Only the buyer can abandon this order';
    END IF;

    IF v_order.status != 'pending_payment' THEN
        RAISE EXCEPTION 'Order is not in pending state';
    END IF;

    -- 2. Update order status
    UPDATE public.orders SET status = 'cancelled_abandoned' WHERE id = p_order_id;

    -- 3. Unlock the listing and remove order_id reference
    UPDATE public.listings 
    SET locked_until = NULL, order_id = NULL 
    WHERE order_id = p_order_id;

    -- Note: Removed the buggy escrow_ledger insert statement that attempted to write
    -- a 0-cent transaction with status 'cancelled', which violated constraints.

END;
$$;
