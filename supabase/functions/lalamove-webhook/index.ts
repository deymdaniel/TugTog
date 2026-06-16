import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.44.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, signature",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

// HMAC signature verification
function buf2hex(buffer: ArrayBuffer) {
  return Array.prototype.map.call(new Uint8Array(buffer), x => ('00' + x.toString(16)).slice(-2)).join('');
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const signatureHeader = req.headers.get("Signature") || req.headers.get("x-lalamove-signature");
    if (!signatureHeader) {
      return new Response(JSON.stringify({ error: "Missing signature header" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" }
      });
    }

    const apiSecret = Deno.env.get("LALAMOVE_SECRET");
    if (!apiSecret) {
      return new Response(JSON.stringify({ error: "LALAMOVE_SECRET is not configured in Edge functions environment." }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" }
      });
    }

    // Read raw body
    const bodyStr = await req.text();

    // Verify signature
    let isSignatureValid = false;

    // Check if it's the local mock signature first
    const supabaseUrl = Deno.env.get("SUPABASE_URL") || "";
    const isLocalSandbox = supabaseUrl.includes("localhost") || 
                           supabaseUrl.includes("127.0.0.1") || 
                           supabaseUrl.includes("kong") || 
                           supabaseUrl.includes("Daniels-MacBook-Air.local");
    
    if (isLocalSandbox && signatureHeader === "mock_signature_for_local_testing") {
      isSignatureValid = true;
    } else {
      // Calculate HMAC-SHA256 of bodyStr using apiSecret
      const encoder = new TextEncoder();
      const key = await crypto.subtle.importKey(
        "raw",
        encoder.encode(apiSecret),
        { name: "HMAC", hash: "SHA-256" },
        false,
        ["sign"]
      );
      const signatureBuffer = await crypto.subtle.sign("HMAC", key, encoder.encode(bodyStr));
      const calculatedHex = buf2hex(signatureBuffer);

      if (signatureHeader === calculatedHex) {
        isSignatureValid = true;
      }
    }

    if (!isSignatureValid) {
      console.warn("Lalamove Webhook: Invalid signature received:", signatureHeader);
      return new Response(JSON.stringify({ error: "Invalid signature" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" }
      });
    }

    const payload = JSON.parse(bodyStr);

    console.log("Received Lalamove Webhook:", JSON.stringify(payload, null, 2));

    const eventType = payload.eventType;
    const orderData = payload.data?.order;
    if (!eventType || !orderData) {
      return new Response(JSON.stringify({ message: "Ignored, missing eventType or order details" }), {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" }
      });
    }

    const lalamoveOrderId = orderData.orderId;

    const supabaseAdmin = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    );

    // Find the associated TugTog order
    const { data: order, error: orderErr } = await supabaseAdmin
      .from("orders")
      .select("id, status")
      .eq("shipping_provider_order_id", lalamoveOrderId)
      .single();

    if (orderErr || !order) {
      console.log(`No TugTog order found matching Lalamove Order ID: ${lalamoveOrderId}`);
      return new Response(JSON.stringify({ message: "Order not found, ignored." }), {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" }
      });
    }

    // Process event types
    if (eventType === "DRIVER_ASSIGNED") {
      const driver = orderData.driverId; // Might be object or ID. Usually we get driver info from GET /v3/orders or the webhook provides it directly.
      // Assuming Lalamove provides driver info in the payload:
      const driverName = orderData.driver?.name || "Lalamove Rider";
      const driverPhone = orderData.driver?.phone || "";
      const driverPlate = orderData.driver?.plateNumber || "";

      await supabaseAdmin.from("orders").update({
        shipping_status_raw: "DRIVER_ASSIGNED",
        shipping_driver_name: driverName,
        shipping_driver_phone: driverPhone,
        shipping_driver_plate: driverPlate,
      }).eq("id", order.id);

    } else if (eventType === "ORDER_STATUS_CHANGED") {
      const newStatus = orderData.status; // e.g. COMPLETED, REJECTED, EXPIRED, CANCELED

      await supabaseAdmin.from("orders").update({
        shipping_status_raw: newStatus
      }).eq("id", order.id);

      if (newStatus === "COMPLETED") {
        // Driver finished the delivery. Change status to delivered so buyer can click Order Received
        if (order.status === "shipped") {
          await supabaseAdmin.from("orders").update({
            status: "delivered",
            updated_at: new Date().toISOString()
          }).eq("id", order.id);
        }
      } else if (["REJECTED", "EXPIRED", "CANCELED"].includes(newStatus)) {
        // Lalamove failed to find a rider or it was cancelled
        // Revert to paid_escrow so seller can try again
        await supabaseAdmin.from("orders").update({
          status: "paid_escrow",
          shipping_provider_order_id: null,
          shipping_share_url: null,
          shipping_driver_name: null,
          shipping_driver_phone: null,
          shipping_driver_plate: null,
          updated_at: new Date().toISOString()
        }).eq("id", order.id);
      }
    }

    return new Response(JSON.stringify({ success: true }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" }
    });

  } catch (error: any) {
    console.error("lalamove-webhook error:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" }
    });
  }
});
