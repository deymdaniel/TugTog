BEGIN;
SELECT plan(6);

-- 1. Check tables exist
SELECT has_table('public', 'chat_rooms', 'chat_rooms table should exist');
SELECT has_table('public', 'messages', 'messages table should exist');

-- 2. Check RLS is enabled
SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.chat_rooms'::regclass),
  'RLS should be enabled on chat_rooms'
);
SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.messages'::regclass),
  'RLS should be enabled on messages'
);

-- 3. Check triggers exist
SELECT trigger_is('public', 'messages', 'tr_update_chat_room_timestamp', 'public', 'trigger_update_chat_room_timestamp', 'tr_update_chat_room_timestamp trigger should exist');
SELECT trigger_is('public', 'messages', 'enforce_message_restricted_fields', 'public', 'check_message_restricted_fields', 'enforce_message_restricted_fields trigger should exist');

SELECT * FROM finish();
ROLLBACK;
