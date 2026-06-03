-- Migration: 20260604000001_security_audit_self_interaction
-- Description: Enforce self-interaction restrictions on favorites, reviews, follows, and orders at the database/RLS level.

-- 1. Enforce favorites policy restriction: Users cannot favorite their own listings
DROP POLICY IF EXISTS "Users can create own favorites" ON public.favorites;
CREATE POLICY "Users can create own favorites"
  ON public.favorites FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = user_id 
    AND EXISTS (
      SELECT 1 FROM public.listings l 
      WHERE l.id = listing_id AND l.seller_id <> auth.uid()
    )
  );

-- 2. Enforce reviews constraint: Users cannot write reviews for themselves
ALTER TABLE public.reviews DROP CONSTRAINT IF EXISTS reviews_cannot_review_self;
ALTER TABLE public.reviews ADD CONSTRAINT reviews_cannot_review_self CHECK (reviewer_id <> reviewee_id);

-- 3. Enforce follows constraint: Users cannot follow themselves
ALTER TABLE public.follows DROP CONSTRAINT IF EXISTS follows_cannot_follow_self;
ALTER TABLE public.follows ADD CONSTRAINT follows_cannot_follow_self CHECK (follower_id <> following_id);

-- 4. Enforce orders constraint: Buyer cannot be the seller of the same order
ALTER TABLE public.orders DROP CONSTRAINT IF EXISTS orders_buyer_different_from_seller;
ALTER TABLE public.orders ADD CONSTRAINT orders_buyer_different_from_seller CHECK (buyer_id <> seller_id);
