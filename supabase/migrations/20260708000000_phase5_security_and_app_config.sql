-- ROLLBACK:
-- DROP TABLE IF EXISTS public.app_config;
-- GRANT EXECUTE ON FUNCTION public.rpc_abandon_escrow_payment(UUID) TO public, anon, authenticated;
-- GRANT EXECUTE ON FUNCTION public.rpc_abandon_escrow_payment_v2(UUID) TO public, anon, authenticated;
-- GRANT EXECUTE ON FUNCTION public.rpc_release_escrow_to_seller(UUID) TO public, anon, authenticated;

-- 1. Tighten EXECUTE privileges on financial RPCs (revoke public/anon access)
REVOKE EXECUTE ON FUNCTION public.rpc_abandon_escrow_payment(UUID) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.rpc_abandon_escrow_payment(UUID) TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.rpc_abandon_escrow_payment_v2(UUID) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.rpc_abandon_escrow_payment_v2(UUID) TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.rpc_release_escrow_to_seller(UUID) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.rpc_release_escrow_to_seller(UUID) TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.rpc_complete_escrow_payment(UUID, TEXT) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.rpc_complete_escrow_payment(UUID, TEXT) TO service_role;

-- 2. Minimum supported version / maintenance mode remote config table
CREATE TABLE IF NOT EXISTS public.app_config (
    platform TEXT PRIMARY KEY CHECK (platform IN ('ios', 'android', 'all')),
    min_supported_version TEXT NOT NULL DEFAULT '1.0.0',
    latest_version TEXT NOT NULL DEFAULT '1.0.0',
    force_update_message TEXT NOT NULL DEFAULT 'A new version of TugTog is required to continue.',
    store_url TEXT NOT NULL DEFAULT '',
    maintenance_mode BOOLEAN NOT NULL DEFAULT false,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.app_config ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can read app_config" ON public.app_config;
CREATE POLICY "Public can read app_config"
    ON public.app_config
    FOR SELECT
    TO anon, authenticated
    USING (true);

-- No INSERT/UPDATE/DELETE policies for clients: only service_role / admins may mutate app_config.

INSERT INTO public.app_config (platform, min_supported_version, latest_version)
VALUES
    ('ios', '1.0.0', '1.0.0'),
    ('android', '1.0.0', '1.0.0')
ON CONFLICT (platform) DO NOTHING;
