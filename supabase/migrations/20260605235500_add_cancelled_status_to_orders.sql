ALTER TABLE public.orders DROP CONSTRAINT IF EXISTS orders_status_check;
ALTER TABLE public.orders ADD CONSTRAINT orders_status_check CHECK (status IN ('pending_payment', 'paid_escrow', 'shipped', 'delivered', 'completed', 'disputed', 'refunded', 'cancelled_abandoned'));
