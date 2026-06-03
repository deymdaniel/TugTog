-- Database migration for J&T Shipping rates and PayMongo escrow transactions

-- 1. Alter listings table
ALTER TABLE public.listings 
  ADD COLUMN order_id UUID REFERENCES public.orders(id) ON DELETE SET NULL,
  ADD COLUMN locked_until TIMESTAMPTZ;

-- 2. Seed shipping_rates table
-- NCR
INSERT INTO public.shipping_rates (region, min_weight_g, max_weight_g, rate_cents)
VALUES 
  ('NCR', 0, 500, 8000),      -- Up to 500g (1-4 CDs) = ₱80.00
  ('NCR', 500, 1500, 12000),  -- 500g - 1.5kg = ₱120.00
  ('NCR', 1500, 3000, 18000)  -- 1.5kg - 3.0kg = ₱180.00
ON CONFLICT (region, min_weight_g, max_weight_g) DO UPDATE 
SET rate_cents = EXCLUDED.rate_cents;

-- Luzon (outside NCR)
INSERT INTO public.shipping_rates (region, min_weight_g, max_weight_g, rate_cents)
VALUES 
  ('Luzon', 0, 500, 12000),
  ('Luzon', 500, 1500, 18000),
  ('Luzon', 1500, 3000, 25000)
ON CONFLICT (region, min_weight_g, max_weight_g) DO UPDATE 
SET rate_cents = EXCLUDED.rate_cents;

-- Visayas
INSERT INTO public.shipping_rates (region, min_weight_g, max_weight_g, rate_cents)
VALUES 
  ('Visayas', 0, 500, 15000),
  ('Visayas', 500, 1500, 22000),
  ('Visayas', 1500, 3000, 30000)
ON CONFLICT (region, min_weight_g, max_weight_g) DO UPDATE 
SET rate_cents = EXCLUDED.rate_cents;

-- Mindanao
INSERT INTO public.shipping_rates (region, min_weight_g, max_weight_g, rate_cents)
VALUES 
  ('Mindanao', 0, 500, 16000),
  ('Mindanao', 500, 1500, 24000),
  ('Mindanao', 1500, 3000, 32000)
ON CONFLICT (region, min_weight_g, max_weight_g) DO UPDATE 
SET rate_cents = EXCLUDED.rate_cents;

-- 3. Stored Procedure for atomic transaction
CREATE OR REPLACE FUNCTION public.rpc_complete_escrow_payment(
  p_order_id UUID,
  p_payment_id TEXT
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
  INSERT INTO public.escrow_ledger (order_id, transaction_type, amount_cents, paymongo_payment_id, status)
  VALUES (p_order_id, 'payment', v_total_price, p_payment_id, 'succeeded');

  -- Platform fee deduction (commission)
  INSERT INTO public.escrow_ledger (order_id, transaction_type, amount_cents, paymongo_payment_id, status)
  VALUES (p_order_id, 'fee', -v_platform_fee, p_payment_id, 'succeeded');

END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';
