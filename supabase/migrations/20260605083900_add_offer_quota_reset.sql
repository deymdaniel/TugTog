-- Add last_price_update_at to listings
ALTER TABLE public.listings ADD COLUMN last_price_update_at TIMESTAMPTZ DEFAULT now() NOT NULL;

-- Trigger to auto-update last_price_update_at when price drops/changes
CREATE OR REPLACE FUNCTION public.set_last_price_update_at()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.price_cents IS DISTINCT FROM OLD.price_cents THEN
    NEW.last_price_update_at = now();
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER tr_set_last_price_update_at
  BEFORE UPDATE OF price_cents ON public.listings
  FOR EACH ROW EXECUTE FUNCTION public.set_last_price_update_at();

-- Update check_message_offer_rules to reset quota on price drop and ignore retracted offers
CREATE OR REPLACE FUNCTION public.check_message_offer_rules()
RETURNS TRIGGER AS $$
DECLARE
  v_offer_count INT;
  v_listing_id UUID;
  v_is_sold BOOLEAN;
  v_last_price_update_at TIMESTAMPTZ;
BEGIN
  -- We only care if this is an offer message
  IF NEW.offer_amount_cents IS NULL THEN
    RETURN NEW;
  END IF;

  -- 1. Ensure the listing isn't sold
  SELECT listing_id INTO v_listing_id FROM public.chat_rooms WHERE id = NEW.room_id;
  SELECT is_sold, last_price_update_at INTO v_is_sold, v_last_price_update_at FROM public.listings WHERE id = v_listing_id;
  
  IF v_is_sold THEN
    RAISE EXCEPTION 'Cannot make an offer on a sold listing.';
  END IF;

  -- 2. Ensure buyer hasn't exceeded 3 offers since the last price drop, ignoring retracted offers
  SELECT COUNT(*) INTO v_offer_count 
  FROM public.messages 
  WHERE room_id = NEW.room_id 
    AND offer_amount_cents IS NOT NULL
    AND offer_status != 'retracted'
    AND created_at >= v_last_price_update_at;

  IF v_offer_count >= 3 THEN
    RAISE EXCEPTION 'You have reached the limit of 3 offers for this listing at its current price. Wait for the seller to lower the price before offering again.';
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';
