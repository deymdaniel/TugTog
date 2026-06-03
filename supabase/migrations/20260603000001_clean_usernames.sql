-- Migration: 20260603000001_clean_usernames
-- Description: Enforce clean usernames (letters, numbers, _, .) and max length of 20 characters

ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS profiles_username_check;

ALTER TABLE public.profiles ADD CONSTRAINT profiles_username_check 
  CHECK (char_length(username) >= 3 AND char_length(username) <= 20 AND username ~ '^[a-zA-Z0-9_.]+$');
