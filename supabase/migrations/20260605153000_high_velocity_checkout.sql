-- Create waitlist table for high velocity checkout
CREATE TABLE public.listing_waitlists (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    listing_id UUID REFERENCES public.listings(id) ON DELETE CASCADE NOT NULL,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW() NOT NULL,
    UNIQUE(listing_id, user_id)
);

-- RLS for listing_waitlists
ALTER TABLE public.listing_waitlists ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can insert themselves into waitlist"
    ON public.listing_waitlists FOR INSERT
    WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can read their own waitlist entries"
    ON public.listing_waitlists FOR SELECT
    USING (auth.uid() = user_id);

CREATE POLICY "Users can delete their own waitlist entries"
    ON public.listing_waitlists FOR DELETE
    USING (auth.uid() = user_id);

-- Create in-app notifications table
CREATE TABLE public.in_app_notifications (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    action_url TEXT,
    is_read BOOLEAN DEFAULT FALSE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW() NOT NULL
);

-- RLS for in_app_notifications
ALTER TABLE public.in_app_notifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can read their own notifications"
    ON public.in_app_notifications FOR SELECT
    USING (auth.uid() = user_id);

CREATE POLICY "Users can update their own notifications"
    ON public.in_app_notifications FOR UPDATE
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete their own notifications"
    ON public.in_app_notifications FOR DELETE
    USING (auth.uid() = user_id);

-- Add to realtime
ALTER PUBLICATION supabase_realtime ADD TABLE public.in_app_notifications;

-- Create RPC to abandon escrow cleanly
CREATE OR REPLACE FUNCTION rpc_abandon_escrow_payment(p_order_id UUID)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_order_status text;
BEGIN
    -- 1. Check if order exists and is pending
    SELECT status INTO v_order_status FROM public.orders WHERE id = p_order_id FOR UPDATE;
    IF v_order_status IS NULL THEN
        RAISE EXCEPTION 'Order not found';
    END IF;

    IF v_order_status != 'pending_payment' THEN
        RAISE EXCEPTION 'Order is not in pending state';
    END IF;

    -- 2. Update order status
    UPDATE public.orders SET status = 'cancelled_abandoned' WHERE id = p_order_id;

    -- 3. Unlock the listing and remove order_id reference
    UPDATE public.listings 
    SET locked_until = NULL, order_id = NULL 
    WHERE order_id = p_order_id;

END;
$$;
