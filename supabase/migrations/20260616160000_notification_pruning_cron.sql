-- ROLLBACK: SELECT cron.unschedule(jobname) FROM cron.job WHERE jobname = 'prune-notifications';
-- Description: Schedule daily notification pruning

CREATE EXTENSION IF NOT EXISTS pg_cron;

-- Unschedule first if it exists to make it idempotent
SELECT cron.unschedule(jobname) FROM cron.job WHERE jobname = 'prune-notifications';

-- Schedule daily at 2 AM
SELECT cron.schedule(
  'prune-notifications',
  '0 2 * * *',
  $$DELETE FROM public.in_app_notifications WHERE created_at < now() - INTERVAL '30 days'$$
);
