-- ROLLBACK:
-- To rollback, you would restore the original versions of these RPCs without the security/timeout additions.

-- 1. Harden rpc_abandon_escrow_payment
CREATE OR REPLACE FUNCTION public.rpc_abandon_escrow_payment(p_order_id UUID)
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

    -- 4. Audit trail in escrow_ledger
    INSERT INTO public.escrow_ledger (order_id, transaction_type, amount_cents, status)
    VALUES (p_order_id, 'refund', 0, 'cancelled');

END;
$$;

-- 2. Harden rpc_complete_escrow_payment
CREATE OR REPLACE FUNCTION public.rpc_complete_escrow_payment(
  p_order_id UUID,
  p_invoice_id TEXT
)
RETURNS VOID AS $$
DECLARE
  v_order_status TEXT;
  v_total_price INTEGER;
  v_platform_fee INTEGER;
BEGIN
  -- Lock the order row for updates
  SELECT status, total_price_cents, platform_fee_cents
  INTO v_order_status, v_total_price, v_platform_fee
  FROM public.orders
  WHERE id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order % not found', p_order_id;
  END IF;

  -- If already paid, do nothing (idempotent)
  IF v_order_status = 'paid_escrow' THEN
    RETURN;
  END IF;

  IF v_order_status <> 'pending_payment' THEN
    RAISE EXCEPTION 'Order cannot be paid in status: %', v_order_status;
  END IF;

  -- 1. Update order status
  UPDATE public.orders
  SET status = 'paid_escrow',
      updated_at = now()
  WHERE id = p_order_id;

  -- 2. Mark listings in the order as sold
  UPDATE public.listings
  SET is_sold = true,
      locked_until = NULL,
      updated_at = now()
  WHERE order_id = p_order_id;

  -- 3. Insert transaction records in escrow_ledger
  -- Incoming payment from buyer
  INSERT INTO public.escrow_ledger (order_id, transaction_type, amount_cents, xendit_invoice_id, status)
  VALUES (p_order_id, 'payment', v_total_price, p_invoice_id, 'succeeded');

  -- Platform fee deduction (commission)
  INSERT INTO public.escrow_ledger (order_id, transaction_type, amount_cents, xendit_invoice_id, status)
  VALUES (p_order_id, 'fee', -v_platform_fee, p_invoice_id, 'succeeded');

END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' SET statement_timeout = '10s';

-- 3. Harden rpc_release_escrow_to_seller
CREATE OR REPLACE FUNCTION public.rpc_release_escrow_to_seller(p_order_id UUID)
RETURNS VOID AS $$
DECLARE
  v_order public.orders%ROWTYPE;
BEGIN
  -- Retrieve the order and lock the row
  SELECT * INTO v_order
  FROM public.orders
  WHERE id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found.';
  END IF;

  -- Security Check: Only the buyer can release the escrow
  IF v_order.buyer_id <> auth.uid() THEN
    RAISE EXCEPTION 'Unauthorized: Only the buyer can mark this order as received.';
  END IF;

  -- State Check: Order must be in shipped or delivered state
  IF v_order.status NOT IN ('shipped', 'delivered') THEN
    RAISE EXCEPTION 'Order cannot be completed from its current state (%).', v_order.status;
  END IF;

  -- Update order status
  UPDATE public.orders
  SET status = 'completed',
      completed_at = now(),
      updated_at = now()
  WHERE id = p_order_id;

END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' SET statement_timeout = '10s';
