-- Initial Schema Setup

-- Enable RLS on all tables by default
-- 1. Profiles Table
CREATE TABLE public.profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  username TEXT UNIQUE NOT NULL CHECK (char_length(username) >= 3),
  full_name TEXT,
  avatar_url TEXT,
  role TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('user', 'seller_pro', 'admin')),
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 2. Listings Table
CREATE TABLE public.listings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  seller_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  title TEXT NOT NULL,
  artist TEXT NOT NULL,
  media_type TEXT NOT NULL CHECK (media_type IN ('CD', 'Vinyl')),
  release_year INTEGER,
  genre TEXT[],
  barcode TEXT,
  condition_grade TEXT NOT NULL CHECK (condition_grade IN ('Mint', 'VG+', 'Good')),
  grading_method TEXT NOT NULL CHECK (grading_method IN ('Play-Tested', 'Visual Grade Only')),
  price_cents INTEGER NOT NULL CHECK (price_cents > 0),
  quantity INTEGER NOT NULL DEFAULT 1 CHECK (quantity >= 0),
  cover_art_url TEXT,
  discogs_id INTEGER,
  is_sold BOOLEAN DEFAULT false NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 3. Orders Table
CREATE TABLE public.orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  buyer_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  seller_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  status TEXT NOT NULL CHECK (status IN ('pending_payment', 'paid_escrow', 'shipped', 'delivered', 'completed', 'disputed', 'refunded')),
  total_price_cents INTEGER NOT NULL CHECK (total_price_cents > 0),
  shipping_fee_cents INTEGER NOT NULL CHECK (shipping_fee_cents >= 0),
  platform_fee_cents INTEGER NOT NULL CHECK (platform_fee_cents >= 0),
  shipping_address JSONB NOT NULL,
  tracking_number TEXT,
  courier_name TEXT,
  delivered_at TIMESTAMPTZ,
  completed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 4. Escrow Ledger Table
CREATE TABLE public.escrow_ledger (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID REFERENCES public.orders(id) ON DELETE CASCADE NOT NULL,
  transaction_type TEXT NOT NULL CHECK (transaction_type IN ('payment', 'payout', 'refund', 'fee')),
  amount_cents INTEGER NOT NULL CHECK (amount_cents <> 0),
  paymongo_payment_id TEXT,
  paymongo_payout_id TEXT,
  status TEXT NOT NULL CHECK (status IN ('pending', 'succeeded', 'failed')),
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 5. Shipping Rates Table
CREATE TABLE public.shipping_rates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  region TEXT NOT NULL,
  min_weight_g INTEGER NOT NULL CHECK (min_weight_g >= 0),
  max_weight_g INTEGER NOT NULL CHECK (max_weight_g > min_weight_g),
  rate_cents INTEGER NOT NULL CHECK (rate_cents >= 0),
  UNIQUE (region, min_weight_g, max_weight_g)
);

-- 6. Disputes Table
CREATE TABLE public.disputes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID REFERENCES public.orders(id) ON DELETE CASCADE NOT NULL,
  reporter_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  reason TEXT NOT NULL,
  video_proof_url TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('pending', 'resolved_refunded', 'resolved_payout', 'dismissed')),
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- Enable RLS across all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.listings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.escrow_ledger ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shipping_rates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.disputes ENABLE ROW LEVEL SECURITY;

-- -------------------------------------------------------------
-- SECURITY FUNCTIONS & TRIGGERS
-- -------------------------------------------------------------

-- Prevent non-admins/system from updating profiles.role
CREATE OR REPLACE FUNCTION public.check_profile_role_update()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.role IS DISTINCT FROM OLD.role AND (auth.role() IS DISTINCT FROM 'service_role') THEN
    RAISE EXCEPTION 'Role changes are restricted to admin/system operations.';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER tr_check_profile_role_update
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.check_profile_role_update();

-- Sync auth.users with public.profiles
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, username, full_name, avatar_url, role)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'username', 'user_' || substr(NEW.id::text, 1, 8)),
    NEW.raw_user_meta_data->>'full_name',
    NEW.raw_user_meta_data->>'avatar_url',
    'user'
  );
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- -------------------------------------------------------------
-- ROW-LEVEL SECURITY (RLS) POLICIES
-- -------------------------------------------------------------

-- Profiles Policies
CREATE POLICY "Public profile view"
  ON public.profiles FOR SELECT
  USING (true);

CREATE POLICY "Users can update own profile"
  ON public.profiles FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- Listings Policies
CREATE POLICY "Public listing view"
  ON public.listings FOR SELECT
  USING (true);

CREATE POLICY "Authenticated users can create listing"
  ON public.listings FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = seller_id);

CREATE POLICY "Sellers can update own listings"
  ON public.listings FOR UPDATE
  TO authenticated
  USING (auth.uid() = seller_id)
  WITH CHECK (auth.uid() = seller_id);

CREATE POLICY "Sellers can delete own listings"
  ON public.listings FOR DELETE
  TO authenticated
  USING (auth.uid() = seller_id);

-- Orders Policies
CREATE POLICY "Buyers and sellers can view own orders"
  ON public.orders FOR SELECT
  TO authenticated
  USING (auth.uid() = buyer_id OR auth.uid() = seller_id);

CREATE POLICY "Buyers can create orders"
  ON public.orders FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = buyer_id);

CREATE POLICY "Involved users can update own orders"
  ON public.orders FOR UPDATE
  TO authenticated
  USING (auth.uid() = buyer_id OR auth.uid() = seller_id)
  WITH CHECK (auth.uid() = buyer_id OR auth.uid() = seller_id);

-- Escrow Ledger Policies
-- Read-only to involved buyer/seller. Write operations restricted entirely (only system/service_role can insert/update).
CREATE POLICY "Involved users can view escrow transactions"
  ON public.escrow_ledger FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.orders
      WHERE orders.id = order_id
      AND (orders.buyer_id = auth.uid() OR orders.seller_id = auth.uid())
    )
  );

-- Shipping Rates Policies
-- Read-only to all authenticated users (needed for checkout calculations). Writes are restricted to admin/system.
CREATE POLICY "Authenticated users can view shipping rates"
  ON public.shipping_rates FOR SELECT
  TO authenticated
  USING (true);

-- Disputes Policies
CREATE POLICY "Involved users can view disputes"
  ON public.disputes FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.orders
      WHERE orders.id = order_id
      AND (orders.buyer_id = auth.uid() OR orders.seller_id = auth.uid())
    )
  );

CREATE POLICY "Involved users can create disputes"
  ON public.disputes FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = reporter_id
    AND EXISTS (
      SELECT 1 FROM public.orders
      WHERE orders.id = order_id
      AND (orders.buyer_id = auth.uid() OR orders.seller_id = auth.uid())
    )
  );

CREATE POLICY "Involved users can update disputes"
  ON public.disputes FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.orders
      WHERE orders.id = order_id
      AND (orders.buyer_id = auth.uid() OR orders.seller_id = auth.uid())
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.orders
      WHERE orders.id = order_id
      AND (orders.buyer_id = auth.uid() OR orders.seller_id = auth.uid())
    )
  );

-- -------------------------------------------------------------
-- STORAGE BUCKETS & STORAGE OBJECT POLICIES
-- -------------------------------------------------------------

-- Initialize Storage Bucket
INSERT INTO storage.buckets (id, name, public)
VALUES ('disputes', 'disputes', false)
ON CONFLICT (id) DO NOTHING;

-- Storage Policies for 'disputes' Bucket
CREATE POLICY "Users can upload dispute videos for their orders"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'disputes'
    AND (
      EXISTS (
        SELECT 1 FROM public.orders
        WHERE orders.id::text = (storage.foldername(name))[1]
        AND (orders.buyer_id = auth.uid() OR orders.seller_id = auth.uid())
      )
    )
  );

CREATE POLICY "Users can read dispute videos for their orders"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'disputes'
    AND (
      EXISTS (
        SELECT 1 FROM public.orders
        WHERE orders.id::text = (storage.foldername(name))[1]
        AND (orders.buyer_id = auth.uid() OR orders.seller_id = auth.uid())
      )
    )
  );
