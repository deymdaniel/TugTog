-- 1. Add is_staff_pick to listings
ALTER TABLE public.listings ADD COLUMN is_staff_pick BOOLEAN DEFAULT false NOT NULL;

-- 2. Create cached_releases table
CREATE TABLE public.cached_releases (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  barcode TEXT UNIQUE NOT NULL,
  title TEXT NOT NULL,
  artist TEXT NOT NULL,
  release_year INTEGER,
  genre TEXT[],
  cover_art_url TEXT,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3. Create reviews table
CREATE TABLE public.reviews (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID REFERENCES public.orders(id) ON DELETE CASCADE UNIQUE NOT NULL,
  reviewer_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  reviewee_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  rating INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
  grading_accuracy INTEGER NOT NULL CHECK (grading_accuracy BETWEEN 1 AND 5),
  comment TEXT,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 4. Create favorites table
CREATE TABLE public.favorites (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  listing_id UUID REFERENCES public.listings(id) ON DELETE CASCADE NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  UNIQUE(user_id, listing_id)
);

-- Enable RLS across new tables
ALTER TABLE public.cached_releases ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.favorites ENABLE ROW LEVEL SECURITY;

-- 5. RLS Policies for cached_releases
-- Allow all authenticated users to read cached releases
CREATE POLICY "Allow authenticated read of cached releases"
  ON public.cached_releases FOR SELECT
  TO authenticated
  USING (true);

-- Allow all authenticated users to insert new cached releases
CREATE POLICY "Allow authenticated insert of cached releases"
  ON public.cached_releases FOR INSERT
  TO authenticated
  WITH CHECK (true);

-- 6. RLS Policies for reviews
-- Anyone can view reviews
CREATE POLICY "Allow public read of reviews"
  ON public.reviews FOR SELECT
  USING (true);

-- Only buyers/sellers involved in the order can write a review, and reviewer_id must match authenticated user
CREATE POLICY "Allow involved users to create reviews"
  ON public.reviews FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = reviewer_id
    AND EXISTS (
      SELECT 1 FROM public.orders
      WHERE orders.id = order_id
      AND (orders.buyer_id = auth.uid() OR orders.seller_id = auth.uid())
    )
  );

-- 7. RLS Policies for favorites
-- Users can manage (read/write/delete) only their own favorites
CREATE POLICY "Users can view own favorites"
  ON public.favorites FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

CREATE POLICY "Users can create own favorites"
  ON public.favorites FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete own favorites"
  ON public.favorites FOR DELETE
  TO authenticated
  USING (auth.uid() = user_id);
