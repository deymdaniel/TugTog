-- Add new columns to chat_rooms for tracking stats
ALTER TABLE public.chat_rooms 
ADD COLUMN last_message TEXT,
ADD COLUMN last_message_at TIMESTAMPTZ,
ADD COLUMN unread_buyer_count INT DEFAULT 0 NOT NULL,
ADD COLUMN unread_seller_count INT DEFAULT 0 NOT NULL;

-- Backfill existing data
UPDATE public.chat_rooms cr
SET 
  last_message = (SELECT content FROM public.messages m WHERE m.room_id = cr.id ORDER BY created_at DESC LIMIT 1),
  last_message_at = (SELECT created_at FROM public.messages m WHERE m.room_id = cr.id ORDER BY created_at DESC LIMIT 1),
  unread_buyer_count = (SELECT count(*) FROM public.messages m WHERE m.room_id = cr.id AND m.sender_id = cr.seller_id AND m.is_read = false),
  unread_seller_count = (SELECT count(*) FROM public.messages m WHERE m.room_id = cr.id AND m.sender_id = cr.buyer_id AND m.is_read = false);

-- Trigger function to update chat_rooms when a new message is inserted
CREATE OR REPLACE FUNCTION public.trigger_update_chat_room_stats()
RETURNS TRIGGER AS $$
DECLARE
    v_buyer_id UUID;
    v_seller_id UUID;
BEGIN
    -- Get the buyer and seller IDs for the room
    SELECT buyer_id, seller_id INTO v_buyer_id, v_seller_id 
    FROM public.chat_rooms 
    WHERE id = NEW.room_id;

    -- Update the chat_room
    UPDATE public.chat_rooms
    SET 
        last_message = NEW.content,
        last_message_at = NEW.created_at,
        updated_at = NEW.created_at,
        unread_buyer_count = CASE 
            WHEN NEW.sender_id = v_seller_id THEN unread_buyer_count + 1 
            ELSE unread_buyer_count 
        END,
        unread_seller_count = CASE 
            WHEN NEW.sender_id = v_buyer_id THEN unread_seller_count + 1 
            ELSE unread_seller_count 
        END
    WHERE id = NEW.room_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';

CREATE TRIGGER tr_update_chat_room_stats
  AFTER INSERT ON public.messages
  FOR EACH ROW EXECUTE FUNCTION public.trigger_update_chat_room_stats();

-- RPC function to mark all messages as read and reset unread count
CREATE OR REPLACE FUNCTION public.mark_chat_room_as_read(room_uuid UUID)
RETURNS void AS $$
DECLARE
    v_buyer_id UUID;
    v_seller_id UUID;
    v_uid UUID := auth.uid();
BEGIN
    SELECT buyer_id, seller_id INTO v_buyer_id, v_seller_id 
    FROM public.chat_rooms 
    WHERE id = room_uuid;

    -- Ensure the user is a participant
    IF v_uid != v_buyer_id AND v_uid != v_seller_id THEN
        RAISE EXCEPTION 'Not authorized';
    END IF;

    -- Update chat room unread counts
    UPDATE public.chat_rooms
    SET 
        unread_buyer_count = CASE WHEN v_uid = v_buyer_id THEN 0 ELSE unread_buyer_count END,
        unread_seller_count = CASE WHEN v_uid = v_seller_id THEN 0 ELSE unread_seller_count END
    WHERE id = room_uuid;

    -- Mark all unread messages as read (optional but keeps data consistent)
    UPDATE public.messages
    SET is_read = true
    WHERE room_id = room_uuid AND sender_id != v_uid AND is_read = false;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';
