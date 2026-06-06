-- Migration: Switch from PayMongo to Xendit
-- Description: Renames columns in escrow_ledger, adds sub_account tracking to profiles, and updates RPC.

-- 1. Profiles Table Update
ALTER TABLE public.profiles ADD COLUMN xendit_sub_account_id TEXT;

-- 2. Escrow Ledger Table Update
ALTER TABLE public.escrow_ledger RENAME COLUMN paymongo_payment_id TO xendit_invoice_id;
ALTER TABLE public.escrow_ledger RENAME COLUMN paymongo_payout_id TO xendit_transfer_id;

-- 3. Stored Procedure Update for atomic transaction
DROP FUNCTION IF EXISTS public.rpc_complete_escrow_payment(UUID, TEXT);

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
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';
