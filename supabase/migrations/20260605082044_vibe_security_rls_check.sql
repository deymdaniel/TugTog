-- Fix the RLS policy to be fully compliant with vibe-security rules.
-- vibe-security rule: "Missing WITH CHECK: Always include WITH CHECK on INSERT and UPDATE policies. 
-- Without it, a user can reassign row ownership or insert rows as another user."

DROP POLICY IF EXISTS "Room participants can update messages" ON public.messages;

CREATE POLICY "Room participants can update messages"
  ON public.messages FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.chat_rooms
      WHERE chat_rooms.id = room_id
      AND (chat_rooms.buyer_id = auth.uid() OR chat_rooms.seller_id = auth.uid())
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.chat_rooms
      WHERE chat_rooms.id = room_id
      AND (chat_rooms.buyer_id = auth.uid() OR chat_rooms.seller_id = auth.uid())
    )
  );
