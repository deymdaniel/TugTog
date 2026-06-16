-- ROLLBACK:
-- DROP INDEX IF EXISTS idx_follows_follower_following;
-- DROP INDEX IF EXISTS idx_follows_following_id;

CREATE UNIQUE INDEX IF NOT EXISTS idx_follows_follower_following ON public.follows(follower_id, following_id);
CREATE INDEX IF NOT EXISTS idx_follows_following_id ON public.follows(following_id);
