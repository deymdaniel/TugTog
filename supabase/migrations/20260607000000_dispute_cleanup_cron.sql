-- Migration to add updated_at to disputes and setup cron cleanup
-- 1. Add updated_at if missing
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='disputes' AND column_name='updated_at') THEN
        ALTER TABLE public.disputes ADD COLUMN updated_at TIMESTAMPTZ DEFAULT now() NOT NULL;
    END IF;
END $$;

-- 2. Add trigger to auto-update updated_at
CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS set_updated_at ON public.disputes;
CREATE TRIGGER set_updated_at
  BEFORE UPDATE ON public.disputes
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

-- 3. Enable pg_cron and pg_net if not enabled
CREATE EXTENSION IF NOT EXISTS pg_cron;
CREATE EXTENSION IF NOT EXISTS pg_net;

-- 4. Schedule daily cleanup job
-- This calls our edge function every day at midnight.
-- Replace the URL with your production project URL later, but pg_net works via localhost in local dev.
SELECT cron.schedule(
  'invoke-dispute-cleanup',
  '0 0 * * *',
  $$
    SELECT net.http_post(
      url:='http://kong:8000/functions/v1/dispute-cleanup',
      headers:='{"Content-Type": "application/json", "Authorization": "Bearer ' || current_setting('app.settings.service_role_key', true) || '"}'::jsonb
    );
  $$
);
