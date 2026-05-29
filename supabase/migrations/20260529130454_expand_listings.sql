-- 1. Drop existing constraint
ALTER TABLE public.listings DROP CONSTRAINT IF EXISTS listings_condition_grade_check;

-- 2. Add new constraint with expanded Goldmine standard grades
ALTER TABLE public.listings ADD CONSTRAINT listings_condition_grade_check 
  CHECK (condition_grade IN (
    'Mint (M)', 
    'Near Mint (NM)', 
    'Very Good Plus (VG+)', 
    'Very Good (VG)', 
    'Good (G)', 
    'Fair (F)', 
    'Poor (P)'
  ));

-- 3. Add new fields for listing details
ALTER TABLE public.listings
  ADD COLUMN IF NOT EXISTS image_urls TEXT[] DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS does_skip BOOLEAN,
  ADD COLUMN IF NOT EXISTS notes TEXT;
