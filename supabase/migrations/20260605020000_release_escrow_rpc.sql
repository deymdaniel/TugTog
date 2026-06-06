-- Migration: Release Escrow RPC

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

  -- Note: We do not insert a payout into escrow_ledger here yet.
  -- The seller's available balance is dynamically calculated as SUM(payments + fees) for completed orders, 
  -- minus any actual withdrawn payouts. So marking the order as completed is enough to "release" it to their balance.
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';
