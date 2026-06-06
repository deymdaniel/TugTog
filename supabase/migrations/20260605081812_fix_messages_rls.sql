-- Drop the restrictive policy that prevented buyers from retracting their own offers
DROP POLICY IF EXISTS "Recipient can update is_read status" ON public.messages;

-- Create a more permissive policy for room participants to update messages.
-- Real security validation (like only buyer retracting, or only recipient marking as read) 
-- is already strictly enforced by the check_message_restricted_fields trigger.
CREATE POLICY "Room participants can update messages"
  ON public.messages FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.chat_rooms
      WHERE chat_rooms.id = room_id
      AND (chat_rooms.buyer_id = auth.uid() OR chat_rooms.seller_id = auth.uid())
    )
  );
