-- 1. Add bio to profiles
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS bio TEXT;

-- 2. Create follows table
CREATE TABLE public.follows (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  follower_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  following_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  UNIQUE(follower_id, following_id)
);

-- 3. RLS for follows
ALTER TABLE public.follows ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow public read of follows"
  ON public.follows FOR SELECT
  USING (true);

CREATE POLICY "Users can follow others"
  ON public.follows FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = follower_id);

CREATE POLICY "Users can unfollow"
  ON public.follows FOR DELETE
  TO authenticated
  USING (auth.uid() = follower_id);

-- 4. RPC for getting profile stats efficiently
CREATE OR REPLACE FUNCTION public.get_profile_stats(target_user_id UUID)
RETURNS JSON AS $$
DECLARE
  avg_rating NUMERIC;
  transaction_count INT;
  likes_count INT;
  followers_count INT;
  following_count INT;
BEGIN
  -- Average rating
  SELECT COALESCE(AVG(rating), 0) INTO avg_rating 
  FROM public.reviews 
  WHERE reviewee_id = target_user_id;
  
  -- Transactions (orders where user is buyer or seller, terminal state)
  SELECT COUNT(id) INTO transaction_count 
  FROM public.orders 
  WHERE (buyer_id = target_user_id OR seller_id = target_user_id) 
  AND status IN ('delivered', 'completed', 'resolved_refunded', 'resolved_payout');
  
  -- Likes count (favorites on user's listings)
  SELECT COUNT(f.id) INTO likes_count 
  FROM public.favorites f
  JOIN public.listings l ON f.listing_id = l.id
  WHERE l.seller_id = target_user_id;

  -- Followers count
  SELECT COUNT(id) INTO followers_count 
  FROM public.follows 
  WHERE following_id = target_user_id;
  
  -- Following count
  SELECT COUNT(id) INTO following_count 
  FROM public.follows 
  WHERE follower_id = target_user_id;

  RETURN json_build_object(
    'avg_rating', avg_rating,
    'transactions', transaction_count,
    'likes', likes_count,
    'followers', followers_count,
    'following', following_count
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
