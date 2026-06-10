-- Add is_system column to public.messages
ALTER TABLE public.messages
  ADD COLUMN is_system BOOLEAN DEFAULT false NOT NULL;

-- Update check_message_restricted_fields trigger to allow updating is_system (if ever needed, though it's set on insert)
CREATE OR REPLACE FUNCTION public.check_message_restricted_fields()
RETURNS TRIGGER AS $$
DECLARE
  v_room RECORD;
BEGIN
    IF auth.role() = 'authenticated' AND NOT (auth.jwt()->>'role' = 'admin') THEN
        -- Allow updating only: is_read, offer_status, offer_expires_at, and technically is_system if it were editable by users (which it shouldn't be, but this just specifies immutable fields)
        IF NEW.id IS DISTINCT FROM OLD.id OR
           NEW.room_id IS DISTINCT FROM OLD.room_id OR
           NEW.sender_id IS DISTINCT FROM OLD.sender_id OR
           NEW.content IS DISTINCT FROM OLD.content OR
           NEW.created_at IS DISTINCT FROM OLD.created_at OR
           NEW.offer_amount_cents IS DISTINCT FROM OLD.offer_amount_cents OR
           NEW.is_system IS DISTINCT FROM OLD.is_system THEN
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
