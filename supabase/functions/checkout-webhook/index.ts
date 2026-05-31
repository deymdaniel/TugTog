import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.21.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "http://127.0.0.1:3000",
  "Access-Control-Allow-Headers": "content-type, paymongo-signature",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

// Verifies HMAC-SHA256 signature from PayMongo header
async function verifyPaymongoSignature(
  rawBody: string,
  signatureHeader: string,
  secretKey: string
): Promise<boolean> {
  try {
    const parts = signatureHeader.split(",");
    let timestamp = "";
    let receivedSig = "";

    for (const part of parts) {
      const [key, value] = part.trim().split("=");
      if (key === "t") {
        timestamp = value;
      } else if (key === "te" || key === "li") {
        // Can be te (test) or li (live) signature
        receivedSig = value;
      }
    }

    if (!timestamp || !receivedSig) {
      console.error("Signature format invalid: missing timestamp or signature value.");
      return false;
    }

    const encoder = new TextEncoder();
    const signaturePayload = `${timestamp}.${rawBody}`;

    const keyBuffer = encoder.encode(secretKey);
    const dataBuffer = encoder.encode(signaturePayload);

    const cryptoKey = await crypto.subtle.importKey(
      "raw",
      keyBuffer,
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"]
    );

    const signatureBuffer = await crypto.subtle.sign(
      "HMAC",
      cryptoKey,
      dataBuffer
    );

    const hashArray = Array.from(new Uint8Array(signatureBuffer));
    const computedSig = hashArray.map(b => b.toString(16).padStart(2, "0")).join("");

    function timingSafeEqual(a: string, b: string): boolean {
      if (a.length !== b.length) return false;
      let result = 0;
      for (let i = 0; i < a.length; i++) {
        result |= a.charCodeAt(i) ^ b.charCodeAt(i);
      }
      return result === 0;
    }

    return timingSafeEqual(computedSig, receivedSig);
  } catch (err) {
    console.error("Error inside verifyPaymongoSignature:", err);
    return false;
  }
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const webhookSignatureSecret = Deno.env.get("PAYMONGO_WEBHOOK_SIGNATURE_KEY") ?? "";

    if (!webhookSignatureSecret) {
      throw new Error("PAYMONGO_WEBHOOK_SIGNATURE_KEY is not configured in Edge functions environment.");
    }

    const supabaseAdmin = createClient(supabaseUrl, supabaseServiceKey);

    // Read raw body for signature verification
    const rawBody = await req.text();
    const signatureHeader = req.headers.get("Paymongo-Signature");

    if (!signatureHeader) {
      console.error("Signature header missing");
      return new Response(JSON.stringify({ error: "Missing Paymongo-Signature header" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Verify signature to prevent webhook injection exploits
    const isValid = await verifyPaymongoSignature(rawBody, signatureHeader, webhookSignatureSecret);
    if (!isValid) {
      console.error("Webhook signature verification failed");
      return new Response(JSON.stringify({ error: "Invalid webhook signature" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Parse body as JSON once verified
    const payload = JSON.parse(rawBody);
    const eventType = payload.data?.attributes?.type;

    console.log(`Processing PayMongo Webhook Event: ${eventType}`);

    if (eventType === "checkout_session.payment.paid") {
      const checkoutSession = payload.data.attributes.data;
      const orderId = checkoutSession?.attributes?.metadata?.order_id;
      
      // PayMongo payments list inside payment_intent
      const payments = checkoutSession?.attributes?.payment_intent?.attributes?.payments;
      const paymentId = payments?.[0]?.id ?? "pay_unknown";

      if (!orderId) {
        console.error("Webhook event missing metadata.order_id");
        return new Response(JSON.stringify({ error: "Missing order_id metadata" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      console.log(`Fulfilling Order: ${orderId} | PayMongo Payment: ${paymentId}`);

      // Call Stored Procedure in database (ensures atomic update of order & ledger)
      const { error: rpcError } = await supabaseAdmin.rpc("rpc_complete_escrow_payment", {
        p_order_id: orderId,
        p_payment_id: paymentId,
      });

      if (rpcError) {
        console.error("RPC rpc_complete_escrow_payment failed:", rpcError);
        throw new Error(`Database RPC update failed: ${rpcError.message}`);
      }

      console.log(`Order ${orderId} successfully updated to paid_escrow`);
    } else {
      console.log(`Ignoring unhandled event type: ${eventType}`);
    }

    return new Response(JSON.stringify({ received: true }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });

  } catch (error: any) {
    console.error("Checkout Webhook Error:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
