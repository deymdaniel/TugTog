-- Migration: Sync Order Status with Listing's is_sold Flag

-- Create the trigger function
CREATE OR REPLACE FUNCTION public.sync_listing_sold_status()
RETURNS TRIGGER AS $$
BEGIN
  -- If the order transitions to paid_escrow, shipped, delivered, or completed
  IF NEW.status IN ('paid_escrow', 'shipped', 'delivered', 'completed') THEN
    UPDATE public.listings
    SET is_sold = true,
        locked_until = NULL,
        updated_at = now()
    WHERE order_id = NEW.id;
  END IF;

  -- If the order gets cancelled or disputed and refunded, un-mark it as sold
  -- (Assuming 'cancelled' or 'refunded' statuses might exist later)
  IF NEW.status IN ('cancelled', 'refunded') THEN
    UPDATE public.listings
    SET is_sold = false,
        updated_at = now()
    WHERE order_id = NEW.id;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create the trigger on the orders table
DROP TRIGGER IF EXISTS trigger_sync_listing_sold_status ON public.orders;
CREATE TRIGGER trigger_sync_listing_sold_status
  AFTER UPDATE OF status ON public.orders
  FOR EACH ROW
  WHEN (OLD.status IS DISTINCT FROM NEW.status)
  EXECUTE FUNCTION public.sync_listing_sold_status();
