-- Migration for Spine OCR Tracking and Monthly Limit Enforcement

-- Create spine_scans tracking table
CREATE TABLE public.spine_scans (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- Enable RLS on spine_scans
ALTER TABLE public.spine_scans ENABLE ROW LEVEL SECURITY;

-- Users can view their own scans history
CREATE POLICY "Users can view own spine scans"
  ON public.spine_scans FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

-- Direct user writes are disallowed (system service role only)
-- No INSERT, UPDATE, or DELETE policies exist for authenticated/anon roles.

-- -------------------------------------------------------------
-- SPIDER SCAN LIMIT ENFORCEMENT FUNCTION
-- -------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.check_spine_scan_limit(target_user_id UUID)
RETURNS BOOLEAN AS $$
DECLARE
  user_role TEXT;
  scan_count INTEGER;
BEGIN
  -- 1. Look up user role
  SELECT role INTO user_role FROM public.profiles WHERE id = target_user_id;

  -- 2. Pro and Admin users have unlimited access
  IF user_role = 'seller_pro' OR user_role = 'admin' THEN
    RETURN TRUE;
  END IF;

  -- 3. Count scans performed by user in the current calendar month
  SELECT count(*)::INTEGER INTO scan_count
  FROM public.spine_scans
  WHERE user_id = target_user_id
    AND created_at >= date_trunc('month', now());

  -- 4. Limit to 3 free scans
  RETURN scan_count < 3;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Redefine check_profile_role_update to allow updates from SECURITY DEFINER functions (like dev_upgrade_user_to_pro)
-- that run as postgres database user.
CREATE OR REPLACE FUNCTION public.check_profile_role_update()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.role IS DISTINCT FROM OLD.role 
     AND (auth.role() IS DISTINCT FROM 'service_role') 
     AND (current_user IS DISTINCT FROM 'postgres') THEN
    RAISE EXCEPTION 'Role changes are restricted to admin/system operations.';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Dev upgrade helper function (bypasses profile.role block for manual testing)
CREATE OR REPLACE FUNCTION public.dev_upgrade_user_to_pro(target_user_id UUID)
RETURNS VOID AS $$
BEGIN
  UPDATE public.profiles SET role = 'seller_pro' WHERE id = target_user_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
