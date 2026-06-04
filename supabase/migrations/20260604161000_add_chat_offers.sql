-- Alter public.messages table to add offer columns
ALTER TABLE public.messages
  ADD COLUMN offer_amount_cents INT CHECK (offer_amount_cents > 0),
  ADD COLUMN offer_status TEXT CHECK (offer_status IN ('pending', 'accepted', 'declined', 'expired', 'retracted')),
  ADD COLUMN offer_expires_at TIMESTAMPTZ;

-- Trigger to check offer rules on insert
CREATE OR REPLACE FUNCTION public.check_message_offer_rules()
RETURNS TRIGGER AS $$
DECLARE
  v_room RECORD;
  v_listing RECORD;
  v_offer_count INT;
BEGIN
  -- If this is not an offer message, let it proceed
  IF NEW.offer_amount_cents IS NULL THEN
    RETURN NEW;
  END IF;

  -- Fetch chat room details
  SELECT * INTO v_room FROM public.chat_rooms WHERE id = NEW.room_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Room not found.';
  END IF;

  -- Fetch listing details
  SELECT * INTO v_listing FROM public.listings WHERE id = v_room.listing_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Listing not found.';
  END IF;

  -- 1. Verify sender is the buyer
  IF NEW.sender_id <> v_room.buyer_id THEN
    RAISE EXCEPTION 'Only the buyer can make an offer.';
  END IF;

  -- 2. Verify listing is not sold
  IF v_listing.is_sold = true THEN
    RAISE EXCEPTION 'Cannot make an offer on a sold listing.';
  END IF;

  -- 3. Verify offer is at least 70% of the listing price
  IF NEW.offer_amount_cents < (v_listing.price_cents * 0.7) THEN
    RAISE EXCEPTION 'Offer must be at least 70%% of the listing price.';
  END IF;

  -- 4. Verify 3-offer rate limit (count how many offers have been sent in this room)
  SELECT COUNT(*) INTO v_offer_count 
  FROM public.messages 
  WHERE room_id = NEW.room_id 
    AND offer_amount_cents IS NOT NULL;
    
  IF v_offer_count >= 3 THEN
    RAISE EXCEPTION 'You have reached the limit of 3 offers for this listing.';
  END IF;

  -- 5. Force status to pending and set pending expiration (48 hours)
  NEW.offer_status := 'pending';
  NEW.offer_expires_at := now() + interval '48 hours';

  -- 6. Auto-expire any existing pending offers in this room
  UPDATE public.messages
  SET offer_status = 'expired'
  WHERE room_id = NEW.room_id
    AND offer_amount_cents IS NOT NULL
    AND offer_status = 'pending';

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';

CREATE TRIGGER tr_check_message_offer_rules
  BEFORE INSERT ON public.messages
  FOR EACH ROW
  EXECUTE FUNCTION public.check_message_offer_rules();

-- Update check_message_restricted_fields to handle offer state machine transitions
CREATE OR REPLACE FUNCTION public.check_message_restricted_fields()
RETURNS TRIGGER AS $$
DECLARE
  v_room RECORD;
BEGIN
    IF auth.role() = 'authenticated' AND NOT (auth.jwt()->>'role' = 'admin') THEN
        -- Allow updating only: is_read, offer_status, and offer_expires_at
        IF NEW.id IS DISTINCT FROM OLD.id OR
           NEW.room_id IS DISTINCT FROM OLD.room_id OR
           NEW.sender_id IS DISTINCT FROM OLD.sender_id OR
           NEW.content IS DISTINCT FROM OLD.content OR
           NEW.created_at IS DISTINCT FROM OLD.created_at OR
           NEW.offer_amount_cents IS DISTINCT FROM OLD.offer_amount_cents THEN
            RAISE EXCEPTION 'Unauthorized to edit key message metadata.';
        END IF;

        -- Offer state machine logic
        IF NEW.offer_status IS DISTINCT FROM OLD.offer_status THEN
            SELECT * INTO v_room FROM public.chat_rooms WHERE id = NEW.room_id;
            
            -- Case 1: Buyer retracts the offer
            IF NEW.offer_status = 'retracted' THEN
                IF auth.uid() <> v_room.buyer_id THEN
                    RAISE EXCEPTION 'Only the buyer can retract their offer.';
                END IF;
                IF OLD.offer_status <> 'pending' THEN
                    RAISE EXCEPTION 'Can only retract pending offers.';
                END IF;
            
            -- Case 2: Seller accepts or declines the offer
            ELSIF NEW.offer_status IN ('accepted', 'declined') THEN
                IF auth.uid() <> v_room.seller_id THEN
                    RAISE EXCEPTION 'Only the seller can accept or decline offers.';
                END IF;
                IF OLD.offer_status <> 'pending' THEN
                    RAISE EXCEPTION 'Offer is no longer pending.';
                END IF;
                
                -- Auto-calculate expiry on acceptance (24 hours)
                IF NEW.offer_status = 'accepted' THEN
                    NEW.offer_expires_at := now() + interval '24 hours';
                END IF;
                
            ELSE
                RAISE EXCEPTION 'Invalid offer status transition.';
            END IF;
        END IF;

        -- Prevent manual edits to offer_expires_at (unless calculated during acceptance)
        IF NEW.offer_expires_at IS DISTINCT FROM OLD.offer_expires_at AND 
           (NEW.offer_status IS NOT DISTINCT FROM OLD.offer_status OR NEW.offer_status <> 'accepted') THEN
            RAISE EXCEPTION 'Cannot modify offer expiration manually.';
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';

-- Cascading auto-expiration on listing updates
CREATE OR REPLACE FUNCTION public.handle_listing_update_for_offers()
RETURNS TRIGGER AS $$
BEGIN
  -- If listing is marked as sold, expire all pending and accepted offers
  IF NEW.is_sold = true AND OLD.is_sold = false THEN
    UPDATE public.messages
    SET offer_status = 'expired'
    WHERE room_id IN (SELECT id FROM public.chat_rooms WHERE listing_id = NEW.id)
      AND offer_amount_cents IS NOT NULL
      AND (offer_status = 'pending' OR offer_status = 'accepted');
  END IF;

  -- If listing price changes, expire all pending offers
  IF NEW.price_cents IS DISTINCT FROM OLD.price_cents THEN
    UPDATE public.messages
    SET offer_status = 'expired'
    WHERE room_id IN (SELECT id FROM public.chat_rooms WHERE listing_id = NEW.id)
      AND offer_amount_cents IS NOT NULL
      AND offer_status = 'pending';
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';

CREATE TRIGGER tr_handle_listing_update_for_offers
  AFTER UPDATE OF is_sold, price_cents ON public.listings
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_listing_update_for_offers();
