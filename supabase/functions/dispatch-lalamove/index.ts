import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.44.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function buf2hex(buffer: ArrayBuffer) {
  return Array.prototype.map.call(new Uint8Array(buffer), x => ('00' + x.toString(16)).slice(-2)).join('');
}

async function signRequest(method: string, path: string, bodyStr: string, apiSecret: string, timestamp: number): Promise<string> {
  const message = `${timestamp}\r\n${method}\r\n${path}\r\n\r\n${bodyStr}`;
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey("raw", encoder.encode(apiSecret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const signatureBuffer = await crypto.subtle.sign("HMAC", key, encoder.encode(message));
  return buf2hex(signatureBuffer);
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

function formatPhoneNumber(phone: string): string {
  const clean = phone.replace(/\D/g, "");
  if (clean.startsWith("639") && clean.length === 12) {
    return "+" + clean;
  }
  if (clean.startsWith("09") && clean.length === 11) {
    return "+63" + clean.substring(1);
  }
  if (clean.startsWith("9") && clean.length === 10) {
    return "+63" + clean;
  }
  return phone.startsWith("+") ? phone : "+" + phone;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const { order_id } = await req.json();
    if (!order_id) throw new Error("Missing order_id");

    const authHeader = req.headers.get('Authorization')!;
    const supabase = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_ANON_KEY') ?? '',
      { global: { headers: { Authorization: authHeader } } }
    );

    // Verify user is the seller of the order
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error("Unauthorized");

    const { data: order, error: orderErr } = await supabase
      .from("orders")
      .select("*, buyer:buyer_id(*), seller:seller_id(*)")
      .eq("id", order_id)
      .single();

    if (orderErr || !order) throw new Error("Order not found");
    if (order.seller_id !== user.id) throw new Error("Only the seller can dispatch the order.");
    if (order.status !== "paid_escrow") throw new Error("Order is not ready for dispatch.");

    const apiKey = Deno.env.get("LALAMOVE_API_KEY");
    const apiSecret = Deno.env.get("LALAMOVE_SECRET");
    if (!apiKey || !apiSecret) {
      throw new Error("LALAMOVE_API_KEY or LALAMOVE_SECRET is not configured in Edge functions environment.");
    }

    // Resolve coordinates and addresses for both seller and buyer
    const sellerCoord = await getCoordinatesAndAddress(order.seller.shipping_address, "seller");
    const buyerCoord = await getCoordinatesAndAddress(order.shipping_address, "buyer");

    const sellerPhone = formatPhoneNumber(order.seller.phone || "");
    const buyerPhone = formatPhoneNumber(order.shipping_address.phone || order.buyer.phone || "");

    if (!sellerPhone) throw new Error("Seller phone number is missing in profile.");
    if (!buyerPhone) throw new Error("Buyer phone number is missing in shipping details.");

    // Determine environment endpoint (sandbox vs production)
    const isProduction = !apiKey.startsWith("pk_test_");
    const lalamoveHost = isProduction ? "https://rest.lalamove.com" : "https://rest.sandbox.lalamove.com";

    // --- STEP 1: CREATE QUOTATION ---
    const qTimestamp = new Date().getTime();
    const qPath = "/v3/quotations";
    
    const quoteBodyObj = {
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

    const quoteBodyStr = JSON.stringify(quoteBodyObj);
    const qSig = await signRequest("POST", qPath, quoteBodyStr, apiSecret, qTimestamp);

    console.log(`Dispatch: Querying Lalamove quotation on ${lalamoveHost}`);
    const qRes = await fetch(`${lalamoveHost}${qPath}`, {
      method: "POST",
      headers: {
        "Authorization": `hmac ${apiKey}:${qTimestamp}:${qSig}`,
        "Market": "PH_MNL",
        "Request-ID": crypto.randomUUID(),
        "Content-Type": "application/json"
      },
      body: quoteBodyStr
    });

    const qData = await qRes.json();
    if (!qRes.ok) {
      console.error("Lalamove Quotation Error in dispatch:", JSON.stringify(qData));
      throw new Error(`Quotation Error: ${qData?.message || qData?.error?.message || qRes.statusText}`);
    }

    const quotationId = qData.data.quotationId;
    const stops = qData.data.stops;
    const pickupStopId = stops[0].stopId;
    const dropoffStopId = stops[1].stopId;

    // --- STEP 2: PLACE ORDER ---
    const oTimestamp = new Date().getTime();
    const oPath = "/v3/orders";

    const orderBodyObj = {
      data: {
        quotationId: quotationId,
        sender: {
          stopId: pickupStopId,
          name: order.seller.full_name || "Seller",
          phone: sellerPhone,
        },
        recipients: [
          {
            stopId: dropoffStopId,
            name: order.buyer.full_name || "Buyer",
            phone: buyerPhone,
            remarks: "FRAGILE (Vinyl/CD). PREPAID via TugTog Platform. Do not collect shipping fee from receiver."
          }
        ],
      }
    };

    const orderBodyStr = JSON.stringify(orderBodyObj);
    const oSig = await signRequest("POST", oPath, orderBodyStr, apiSecret, oTimestamp);

    console.log(`Dispatch: Creating Lalamove order on ${lalamoveHost}`);
    const oRes = await fetch(`${lalamoveHost}${oPath}`, {
      method: "POST",
      headers: {
        "Authorization": `hmac ${apiKey}:${oTimestamp}:${oSig}`,
        "Market": "PH_MNL",
        "Request-ID": crypto.randomUUID(),
        "Content-Type": "application/json"
      },
      body: orderBodyStr
    });

    const oData = await oRes.json();
    if (!oRes.ok) {
      console.error("Lalamove Order Placement Error in dispatch:", JSON.stringify(oData));
      throw new Error(`Order Placement Error: ${oData?.message || oData?.error?.message || oRes.statusText}`);
    }

    const lalamoveOrderId = oData.data.orderId;
    const shareLink = oData.data.shareLink;

    // --- STEP 3: UPDATE SUPABASE DATABASE ---
    // Use the Service Role Key to bypass the restricted fields trigger when syncing listing status
    const supabaseAdmin = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    );

    const { error: updateErr } = await supabaseAdmin
      .from("orders")
      .update({
        status: "shipped",
        shipping_share_url: shareLink,
        shipping_provider_order_id: lalamoveOrderId,
        tracking_number: lalamoveOrderId,
        courier_name: "Lalamove",
        updated_at: new Date().toISOString()
      })
      .eq("id", order_id);

    if (updateErr) throw updateErr;

    return new Response(JSON.stringify({ success: true, shareLink }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" }
    });

  } catch (error: any) {
    console.error("dispatch-lalamove error:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 400,
      headers: { ...corsHeaders, "Content-Type": "application/json" }
    });
  }
});
