import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.21.0";
import { isLocalSandbox, timingSafeEqual } from "../_shared/security.ts";

// Webhooks are server-to-server and do not require CORS headers.

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok");
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const xenditWebhookToken = Deno.env.get("XENDIT_WEBHOOK_TOKEN") ?? "";

    if (!xenditWebhookToken) {
      throw new Error("XENDIT_WEBHOOK_TOKEN is not configured in Edge functions environment.");
    }

    const supabaseAdmin = createClient(supabaseUrl, supabaseServiceKey);

    // Verify Xendit Webhook Token
    const callbackToken = req.headers.get("x-callback-token");

    if (!callbackToken) {
      console.error("Callback token missing");
      return new Response(JSON.stringify({ error: "Missing x-callback-token header" }), {
        status: 401,
        headers: { "Content-Type": "application/json" },
      });
    }

    const isMockAllowed =
      isLocalSandbox(supabaseUrl) &&
      xenditWebhookToken === "mock_xendit_webhook_token";
    if (!isMockAllowed && !timingSafeEqual(callbackToken, xenditWebhookToken)) {
      console.error("Webhook token verification failed");
      return new Response(JSON.stringify({ error: "Invalid webhook token" }), {
        status: 401,
        headers: { "Content-Type": "application/json" },
      });
    }

    const payload = await req.json();
    const status = payload.status;
    const invoiceId = payload.id;
    const orderId = payload.external_id;

    console.log(`Processing Xendit Webhook | Status: ${status} | Invoice: ${invoiceId}`);

    if (status === "PAID" || status === "SETTLED") {
      if (!orderId) {
        console.error("Webhook event missing external_id (order_id)");
        return new Response(JSON.stringify({ error: "Missing external_id" }), {
          status: 400,
          headers: { "Content-Type": "application/json" },
        });
      }

      console.log(`Fulfilling Order: ${orderId} | Xendit Invoice: ${invoiceId}`);

      // Validate UUID format before calling database RPC to avoid Postgres type errors during Xendit test pings
      const uuidRegex = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
      if (!uuidRegex.test(orderId)) {
        console.warn(`Ignoring webhook event: external_id '${orderId}' is not a valid UUID (likely a test webhook).`);
        return new Response(JSON.stringify({ received: true, ignored: true, reason: "Invalid UUID format for external_id" }), {
          status: 200,
          headers: { "Content-Type": "application/json" },
        });
      }

      // Call Stored Procedure in database (ensures atomic update of order & ledger)
      const { error: rpcError } = await supabaseAdmin.rpc("rpc_complete_escrow_payment", {
        p_order_id: orderId,
        p_invoice_id: invoiceId,
      });

      if (rpcError) {
        console.error("RPC rpc_complete_escrow_payment failed:", rpcError);
        throw new Error(`Database RPC update failed: ${rpcError.message}`);
      }

      console.log(`Order ${orderId} successfully updated to paid_escrow`);

      // Inject system message to the chat room if it exists
      const { data: listingData } = await supabaseAdmin.from("listings").select("id").eq("order_id", orderId).maybeSingle();
      const { data: orderData } = await supabaseAdmin.from("orders").select("buyer_id").eq("id", orderId).maybeSingle();

      if (listingData && orderData) {
        const { data: chatRoom } = await supabaseAdmin
          .from("chat_rooms")
          .select("id")
          .eq("listing_id", listingData.id)
          .eq("buyer_id", orderData.buyer_id)
          .maybeSingle();

        if (chatRoom) {
          await supabaseAdmin.from("messages").insert({
            room_id: chatRoom.id,
            sender_id: orderData.buyer_id,
            content: "✅ Payment secured in Escrow! You may now ship the item.",
            is_system: true
          });
        }
      }
    } else if (status === "EXPIRED") {
      if (!orderId) {
        console.error("Webhook event missing external_id (order_id)");
        return new Response(JSON.stringify({ error: "Missing external_id" }), { status: 400 });
      }

      console.log(`Order Abandoned: ${orderId} | Xendit Invoice: ${invoiceId}`);

      // Look up listing before the RPC clears its order_id link
      const { data: listingData } = await supabaseAdmin
        .from("listings")
        .select("id, title")
        .eq("order_id", orderId)
        .maybeSingle();

      // Call Stored Procedure to abandon order and unlock listing
      const { error: rpcError } = await supabaseAdmin.rpc("rpc_abandon_escrow_payment_v2", {
        p_order_id: orderId,
      });

      if (rpcError) {
        if (rpcError.message.includes("not in pending state")) {
          console.log("Order already abandoned or paid, ignoring EXPIRED webhook safely.");
          return new Response("ok", { status: 200 });
        }
        console.error("RPC rpc_abandon_escrow_payment_v2 failed:", rpcError);
        throw new Error(`Database RPC update failed: ${rpcError.message}`);
      }

      if (listingData) {
        // Find everyone in the waitlist for this listing
        const { data: waitlist } = await supabaseAdmin
          .from("listing_waitlists")
          .select("user_id")
          .eq("listing_id", listingData.id);

        if (waitlist && waitlist.length > 0) {
          const notifications = waitlist.map((w: any) => ({
            user_id: w.user_id,
            title: "Item Available",
            message: `Good news! The reservation for **${listingData.title}** has expired. It is now available for purchase.`,
            action_url: `/listing/${listingData.id}`
          }));

          await supabaseAdmin.from("in_app_notifications").insert(notifications);
          
          // Clear waitlist so they aren't spammed endlessly if multiple buyers abandon
          await supabaseAdmin.from("listing_waitlists").delete().eq("listing_id", listingData.id);
          
          console.log(`Pinged waitlist of ${waitlist.length} users for listing ${listingData.id}`);
        }
      }
    } else {
      console.log(`Ignoring unhandled invoice status: ${status}`);
    }

    return new Response(JSON.stringify({ received: true }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });

  } catch (error: any) {
    console.error("Checkout Webhook Error:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
