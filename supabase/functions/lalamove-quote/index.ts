import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.21.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

// Helper for hex encoding the HMAC signature buffer
function buf2hex(buffer: ArrayBuffer) {
  return Array.prototype.map.call(new Uint8Array(buffer), x => ('00' + x.toString(16)).slice(-2)).join('');
}

async function geocodeAddress(addressStr: string): Promise<{ lat: string; lng: string } | null> {
  const cleanStr = addressStr.trim();
  if (!cleanStr) return null;

  try {
    const url = `https://nominatim.openstreetmap.org/search?q=${encodeURIComponent(cleanStr)}&format=json&limit=1`;
    const response = await fetch(url, {
      headers: {
        "User-Agent": "TugTog-App/1.0 (contact@tugtog.com)"
      }
    });
    if (response.ok) {
      const results = await response.json();
      if (results && results.length > 0) {
        return {
          lat: results[0].lat,
          lng: results[0].lon
        };
      }
    }
  } catch (e) {
    console.error(`Geocoding error for "${addressStr}":`, e);
  }

  // Fallback try: split by comma and take last 2 parts (usually city, province)
  const parts = cleanStr.split(",");
  if (parts.length > 2) {
    const fallbackStr = parts.slice(-2).join(",").trim();
    try {
      const url = `https://nominatim.openstreetmap.org/search?q=${encodeURIComponent(fallbackStr)}&format=json&limit=1`;
      const response = await fetch(url, {
        headers: {
          "User-Agent": "TugTog-App/1.0 (contact@tugtog.com)"
        }
      });
      if (response.ok) {
        const results = await response.json();
        if (results && results.length > 0) {
          return {
            lat: results[0].lat,
            lng: results[0].lon
          };
        }
      }
    } catch (e) {
      console.error(`Fallback geocoding error for "${fallbackStr}":`, e);
    }
  }

  return null;
}

async function getCoordinatesAndAddress(
  address: any,
  label: string
): Promise<{ lat: string; lng: string; addressStr: string }> {
  if (!address) {
    throw new Error(`Missing address details for ${label}.`);
  }

  let lat = address.latitude;
  let lng = address.longitude;
  const street = address.street || "";
  const city = address.city || "";
  const province = address.province || "";
  const postalCode = address.postal_code || "";
  const region = address.region || "";

  const addressStr = [street, city, province, postalCode, region]
    .filter(Boolean)
    .join(", ");

  if (!addressStr) {
    throw new Error(`Address string is empty for ${label}.`);
  }

  if (lat && lng && lat !== 0 && lng !== 0) {
    return {
      lat: lat.toString(),
      lng: lng.toString(),
      addressStr
    };
  }

  console.log(`Coordinates missing/zero for ${label}. Geocoding address: "${addressStr}"`);
  const geocoded = await geocodeAddress(addressStr);
  if (!geocoded) {
    throw new Error(`Could not resolve coordinates for ${label} address: "${addressStr}". Please check that the address is specific and valid.`);
  }

  return {
    lat: geocoded.lat,
    lng: geocoded.lng,
    addressStr
  };
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const { buyer_address, seller_id } = await req.json();
    if (!seller_id) {
      return new Response(JSON.stringify({ error: "Missing seller_id in request payload" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" }
      });
    }

    const apiKey = Deno.env.get("LALAMOVE_API_KEY");
    const apiSecret = Deno.env.get("LALAMOVE_SECRET");
    if (!apiKey || !apiSecret) {
      return new Response(JSON.stringify({ error: "LALAMOVE_API_KEY or LALAMOVE_SECRET is not configured in Edge functions environment." }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" }
      });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    if (!supabaseUrl || !supabaseServiceKey) {
      return new Response(JSON.stringify({ error: "SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY is not configured in Edge functions environment." }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" }
      });
    }

    const supabaseAdmin = createClient(supabaseUrl, supabaseServiceKey);

    // Fetch the seller's profile
    const { data: sellerData } = await supabaseAdmin
      .from("profiles")
      .select("shipping_address")
      .eq("id", seller_id)
      .maybeSingle();

    // Default fallback address in Metro Manila if seller hasn't set one yet
    const defaultSellerAddress = {
      street: "Taft Ave",
      city: "Manila",
      province: "Metro Manila",
      postal_code: "1000",
      region: "NCR",
      latitude: 14.5995,
      longitude: 120.9842
    };

    const seller_address = sellerData?.shipping_address && Object.keys(sellerData.shipping_address).length > 0
      ? sellerData.shipping_address
      : defaultSellerAddress;

    // Resolve coordinates and addresses for both seller and buyer
    let sellerCoord;
    let buyerCoord;
    try {
      sellerCoord = await getCoordinatesAndAddress(seller_address, "seller");
      buyerCoord = await getCoordinatesAndAddress(buyer_address, "buyer");
    } catch (coordErr: any) {
      console.warn("Coordinate resolution fallback activated:", coordErr?.message);
      return new Response(
        JSON.stringify({
          shipping_fee_cents: 15000,
          quotation_id: `fallback_quote_${Date.now()}`
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const timestamp = new Date().getTime();
    const method = "POST";
    const path = "/v3/quotations";
    
    // Construct Lalamove v3 payload with actual geocoded stops
    const bodyObj = {
      data: {
        serviceType: "MOTORCYCLE",
        language: "en_PH",
        stops: [
          {
            coordinates: { lat: sellerCoord.lat, lng: sellerCoord.lng },
            address: sellerCoord.addressStr
          },
          {
            coordinates: { lat: buyerCoord.lat, lng: buyerCoord.lng },
            address: buyerCoord.addressStr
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

    // Determine environment endpoint (sandbox vs production)
    const isProduction = !apiKey.startsWith("pk_test_");
    const lalamoveHost = isProduction ? "https://rest.lalamove.com" : "https://rest.sandbox.lalamove.com";

    console.log(`Querying Lalamove quotation on ${lalamoveHost} (isProduction: ${isProduction}). stops:`, JSON.stringify(bodyObj.data.stops));

    // Execute Request
    const lalaRes = await fetch(`${lalamoveHost}${path}`, {
      method: "POST",
      headers: {
        "Authorization": authorization,
        "Market": "PH_MNL",
        "Request-ID": crypto.randomUUID(),
        "Content-Type": "application/json"
      },
      body: bodyStr
    });

    const lalaData = await lalaRes.json();
    
    if (!lalaRes.ok) {
      console.error(`Lalamove Quoting Engine API Error (${lalaRes.status}):`, JSON.stringify(lalaData));
      throw new Error(`Lalamove Error: ${lalaData?.message || lalaData?.error?.message || lalaRes.statusText}`);
    }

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
    // Return baseline shipping fee (₱150.00) so checkout is never blocked
    return new Response(
      JSON.stringify({
        shipping_fee_cents: 15000,
        quotation_id: `fallback_quote_${Date.now()}`
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
