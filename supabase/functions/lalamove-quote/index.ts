import { serve } from "https://deno.land/std@0.168.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

// Helper for hex encoding the HMAC signature buffer
function buf2hex(buffer: ArrayBuffer) {
  return Array.prototype.map.call(new Uint8Array(buffer), x => ('00' + x.toString(16)).slice(-2)).join('');
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const { buyer_address, seller_id } = await req.json();

    const apiKey = Deno.env.get("LALAMOVE_API_KEY") || "pk_test_d455889f746d91a5ddf065cba90dc3b5";
    const apiSecret = Deno.env.get("LALAMOVE_SECRET") || "sk_test_gOnu/mVUOu5yRva0TU3w7sfo6ADp/WE1Mh+10HPzez2U1/DF11fOn0MjbFJLTAvv";

    const timestamp = new Date().getTime();
    const method = "POST";
    const path = "/v3/quotations";
    
    // Construct Lalamove v3 payload
    const bodyObj = {
      data: {
        serviceType: "MOTORCYCLE",
        language: "en_PH",
        stops: [
          {
            coordinates: { lat: "14.5843", lng: "121.0565" }, // Mock SM Megamall
            address: "SM Megamall, EDSA, Mandaluyong City, Metro Manila"
          },
          {
            coordinates: { lat: "14.5524", lng: "121.0250" }, // Mock Glorietta 4
            address: "Glorietta 4, Ayala Center, Makati City, Metro Manila"
          }
        ],
        item: {
          quantity: "1",
          weight: "LESS_THAN_3KG",
          categories: ["PARCEL"],
          handlingInstructions: ["FRAGILE"]
        }
      }
    };

    const bodyStr = JSON.stringify(bodyObj);

    // Lalamove requires HMAC-SHA256 signature
    const message = `${timestamp}\r\n${method}\r\n${path}\r\n\r\n${bodyStr}`;
    
    const encoder = new TextEncoder();
    const key = await crypto.subtle.importKey(
      "raw",
      encoder.encode(apiSecret),
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"]
    );
    const signatureBuffer = await crypto.subtle.sign("HMAC", key, encoder.encode(message));
    const signatureHex = buf2hex(signatureBuffer);

    const authorization = `hmac ${apiKey}:${timestamp}:${signatureHex}`;

    // Execute Request to Sandbox
    const lalaRes = await fetch(`https://rest.sandbox.lalamove.com${path}`, {
      method: "POST",
      headers: {
        "Authorization": authorization,
        "Market": "PH_MNL",
        "Request-ID": crypto.randomUUID(), // v3 requires Request-ID
        "Content-Type": "application/json"
      },
      body: bodyStr
    });

    const lalaData = await lalaRes.json();
    
    if (!lalaRes.ok) {
      console.error("Lalamove Sandbox Error:", JSON.stringify(lalaData));
      throw new Error(`Lalamove Error: ${lalaData?.message || lalaRes.statusText}`);
    }

    // Lalamove returns price as a string (e.g. "150.00")
    const priceStr = lalaData.data.priceBreakdown.total;
    const priceCents = Math.round(parseFloat(priceStr) * 100);

    return new Response(
      JSON.stringify({
        shipping_fee_cents: priceCents,
        quotation_id: lalaData.data.quotationId
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error: any) {
    console.error("Lalamove Quoting Engine error:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});

// trigger reload
