-- ROLLBACK:
-- ALTER TABLE public.profiles DROP COLUMN IF EXISTS last_seen_at;
-- SELECT cron.unschedule(jobname) FROM cron.job WHERE jobname = 'auto-cancel-unfulfilled-orders';
-- DROP FUNCTION IF EXISTS public.rpc_auto_cancel_unfulfilled_orders();
-- (To restore search_listings and get_trending_listings to original states, run migrations 20260610171312 and 20260604000000 respectively)

-- 1. Add last_seen_at column to profiles table
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS last_seen_at TIMESTAMPTZ DEFAULT now() NOT NULL;

-- 2. Update search_listings to filter out listings from sellers inactive for > 30 days
CREATE OR REPLACE FUNCTION public.search_listings(
    search_query TEXT,
    filter_media_type TEXT DEFAULT NULL,
    filter_genre TEXT DEFAULT NULL,
    filter_condition TEXT DEFAULT NULL,
    max_price_cents INTEGER DEFAULT NULL,
    include_sold BOOLEAN DEFAULT FALSE,
    p_limit INTEGER DEFAULT 20,
    p_offset INTEGER DEFAULT 0
)
RETURNS SETOF public.listings
LANGUAGE sql
SECURITY INVOKER
AS $$
    SELECT l.*
    FROM public.listings l
    JOIN public.profiles p ON l.seller_id = p.id
    WHERE 
        -- If no query is provided, skip text matching
        (search_query IS NULL OR search_query = '' OR 
         l.search_text ILIKE '%' || search_query || '%' OR
         similarity(l.search_text, search_query) > 0.1)
        
        -- Apply explicit filters if provided
        AND (filter_media_type IS NULL OR l.media_type = filter_media_type)
        
        -- Use ILIKE to match partial words inside the genre array (e.g. 'Metal' matches 'nu metal')
        AND (filter_genre IS NULL OR array_to_string(l.genre, ' ') ILIKE '%' || filter_genre || '%')
        
        -- Filter by seller activity: hide listings from sellers inactive for > 30 days unless include_sold is true
        AND (include_sold = TRUE OR p.last_seen_at >= now() - interval '30 days')
        
        AND (filter_condition IS NULL OR l.condition_grade = filter_condition)
        AND (max_price_cents IS NULL OR l.price_cents <= max_price_cents)
        
        -- Filter sold items unless include_sold is true
        AND (include_sold = TRUE OR l.is_sold = FALSE)
    ORDER BY 
        -- Rank by similarity first
        similarity(l.search_text, COALESCE(search_query, '')) DESC,
        -- Fallback to newest listings
        l.created_at DESC
    LIMIT p_limit
    OFFSET p_offset;
$$;

-- 3. Update get_trending_listings to filter out inactive sellers
CREATE OR REPLACE FUNCTION public.get_trending_listings()
RETURNS SETOF public.listings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  RETURN QUERY
  SELECT l.*
  FROM public.listings l
  JOIN public.profiles p ON l.seller_id = p.id
  LEFT JOIN public.favorites f ON f.listing_id = l.id
  WHERE l.is_sold = FALSE
    AND (l.locked_until IS NULL OR l.locked_until < pg_catalog.now())
    AND p.last_seen_at >= pg_catalog.now() - interval '30 days'
  GROUP BY l.id, l.created_at
  ORDER BY COUNT(f.id) DESC, l.created_at DESC
  LIMIT 10;
END;
$$;

-- 4. Create rpc_auto_cancel_unfulfilled_orders
CREATE OR REPLACE FUNCTION public.rpc_auto_cancel_unfulfilled_orders()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
SET statement_timeout = '10s'
AS $$
DECLARE
  v_order RECORD;
BEGIN
  -- Select and lock all unfulfilled orders older than 72 hours
  FOR v_order IN 
    SELECT id, total_price_cents 
    FROM public.orders 
    WHERE status = 'paid_escrow' 
      AND updated_at <= pg_catalog.now() - interval '72 hours'
    FOR UPDATE
  LOOP
    -- Double check status inside loop
    IF EXISTS (SELECT 1 FROM public.orders WHERE id = v_order.id AND status = 'paid_escrow') THEN
      -- Update status
      UPDATE public.orders 
      SET status = 'refunded', updated_at = pg_catalog.now() 
      WHERE id = v_order.id;

      -- Unmark listing as sold and unlink order
      UPDATE public.listings
      SET is_sold = false, order_id = null, locked_until = null, updated_at = pg_catalog.now()
      WHERE order_id = v_order.id;

      -- Add refund entry in escrow_ledger
      INSERT INTO public.escrow_ledger (order_id, transaction_type, amount_cents, status)
      VALUES (v_order.id, 'refund', -v_order.total_price_cents, 'succeeded');
    END IF;
  END LOOP;
END;
$$;

-- 5. Schedule hourly pg_cron job for auto-cancellation
CREATE EXTENSION IF NOT EXISTS pg_cron;
SELECT cron.unschedule(jobname) FROM cron.job WHERE jobname = 'auto-cancel-unfulfilled-orders';
SELECT cron.schedule(
  'auto-cancel-unfulfilled-orders',
  '0 * * * *', -- runs every hour
  $$SELECT public.rpc_auto_cancel_unfulfilled_orders()$$
);
