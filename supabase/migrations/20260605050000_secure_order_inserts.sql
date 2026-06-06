-- Drop the insecure INSERT policy that allowed clients to bypass the Edge Function
DROP POLICY IF EXISTS "Buyers can create orders" ON public.orders;

-- Add a comment explaining why this was dropped
COMMENT ON TABLE public.orders IS 'Orders must only be inserted via the checkout-session Edge Function using the service_role key to prevent client-side forgery of prices and locks.';
