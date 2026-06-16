import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.21.0";

const corsHeaders = {
  // Disabling wildcard CORS for financial endpoints.
  // In production, parse req.headers.get('origin') against an allowlist.
  "Access-Control-Allow-Origin": "http://127.0.0.1:3000",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
};

// Frosted success HTML page
const successHtml = `
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Payment Successful - TugTog</title>
  <link href="https://fonts.googleapis.com/css2?family=Outfit:wght@400;600;800&display=swap" rel="stylesheet">
  <style>
    body {
      margin: 0;
      padding: 0;
      min-height: 100vh;
      display: flex;
      align-items: center;
      justify-content: center;
      background: linear-gradient(135deg, #0f172a 0%, #1e1b4b 100%);
      font-family: 'Outfit', sans-serif;
      color: #f8fafc;
      overflow: hidden;
    }
    .circle {
      position: absolute;
      border-radius: 50%;
      background: linear-gradient(135deg, #3b82f6 0%, #8b5cf6 100%);
      filter: blur(80px);
      z-index: 0;
      opacity: 0.15;
    }
    .circle-1 { width: 300px; height: 300px; top: -100px; left: -100px; }
    .circle-2 { width: 400px; height: 400px; bottom: -150px; right: -150px; }
    
    .card {
      background: rgba(255, 255, 255, 0.03);
      backdrop-filter: blur(16px);
      border: 1px solid rgba(255, 255, 255, 0.08);
      border-radius: 24px;
      padding: 40px;
      width: 90%;
      max-width: 400px;
      text-align: center;
      box-shadow: 0 20px 40px rgba(0, 0, 0, 0.3);
      z-index: 10;
      animation: fadeInUp 0.6s cubic-bezier(0.16, 1, 0.3, 1) forwards;
    }
    .icon-container {
      width: 80px;
      height: 80px;
      background: rgba(16, 185, 129, 0.1);
      border: 1px solid rgba(16, 185, 129, 0.2);
      border-radius: 50%;
      display: flex;
      align-items: center;
      justify-content: center;
      margin: 0 auto 24px;
      color: #10b981;
    }
    h1 {
      margin: 0 0 12px;
      font-weight: 800;
      font-size: 24px;
      letter-spacing: -0.02em;
    }
    p {
      margin: 0 0 32px;
      color: #94a3b8;
      font-size: 15px;
      line-height: 1.5;
    }
    .btn {
      display: block;
      background: #f8fafc;
      color: #0f172a;
      text-decoration: none;
      padding: 14px;
      border-radius: 12px;
      font-weight: 600;
      font-size: 14px;
      transition: all 0.2s;
    }
    .btn:hover {
      transform: translateY(-2px);
      box-shadow: 0 8px 16px rgba(255, 255, 255, 0.1);
    }
    @keyframes fadeInUp {
      from { opacity: 0; transform: translateY(20px); }
      to { opacity: 1; transform: translateY(0); }
    }
  </style>
</head>
<body>
  <div class="circle circle-1"></div>
  <div class="circle circle-2"></div>
  <div class="card">
    <div class="icon-container">
      <svg width="36" height="36" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><path d="M22 11.08V12a10 10 0 1 1-5.93-9.14"></path><polyline points="22 4 12 14.01 9 11.01"></polyline></svg>
    </div>
    <h1>Payment Complete</h1>
    <p>Your escrow deposit was received successfully. You may now return to the TugTog app to track your shipping details.</p>
    <a href="#" class="btn" onclick="window.close(); return false;">Done</a>
  </div>
</body>
</html>
`;

// Frosted cancel HTML page
const cancelHtml = `
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Payment Cancelled - TugTog</title>
  <link href="https://fonts.googleapis.com/css2?family=Outfit:wght@400;600;800&display=swap" rel="stylesheet">
  <style>
    body {
      margin: 0;
      padding: 0;
      min-height: 100vh;
      display: flex;
      align-items: center;
      justify-content: center;
      background: linear-gradient(135deg, #0f172a 0%, #1e1b4b 100%);
      font-family: 'Outfit', sans-serif;
      color: #f8fafc;
      overflow: hidden;
    }
    .circle {
      position: absolute;
      border-radius: 50%;
      background: linear-gradient(135deg, #ef4444 0%, #f97316 100%);
      filter: blur(80px);
      z-index: 0;
      opacity: 0.12;
    }
    .circle-1 { width: 300px; height: 300px; top: -100px; left: -100px; }
    .circle-2 { width: 400px; height: 400px; bottom: -150px; right: -150px; }
    
    .card {
      background: rgba(255, 255, 255, 0.03);
      backdrop-filter: blur(16px);
      border: 1px solid rgba(255, 255, 255, 0.08);
      border-radius: 24px;
      padding: 40px;
      width: 90%;
      max-width: 400px;
      text-align: center;
      box-shadow: 0 20px 40px rgba(0, 0, 0, 0.3);
      z-index: 10;
      animation: fadeInUp 0.6s cubic-bezier(0.16, 1, 0.3, 1) forwards;
    }
    .icon-container {
      width: 80px;
      height: 80px;
      background: rgba(239, 68, 68, 0.1);
      border: 1px solid rgba(239, 68, 68, 0.2);
      border-radius: 50%;
      display: flex;
      align-items: center;
      justify-content: center;
      margin: 0 auto 24px;
      color: #ef4444;
    }
    h1 {
      margin: 0 0 12px;
      font-weight: 800;
      font-size: 24px;
      letter-spacing: -0.02em;
    }
    p {
      margin: 0 0 32px;
      color: #94a3b8;
      font-size: 15px;
      line-height: 1.5;
    }
    .btn {
      display: block;
      background: #f8fafc;
      color: #0f172a;
      text-decoration: none;
      padding: 14px;
      border-radius: 12px;
      font-weight: 600;
      font-size: 14px;
      transition: all 0.2s;
    }
    .btn:hover {
      transform: translateY(-2px);
      box-shadow: 0 8px 16px rgba(255, 255, 255, 0.1);
    }
    @keyframes fadeInUp {
      from { opacity: 0; transform: translateY(20px); }
      to { opacity: 1; transform: translateY(0); }
    }
  </style>
</head>
<body>
  <div class="circle circle-1"></div>
  <div class="circle circle-2"></div>
  <div class="card">
    <div class="icon-container">
      <svg width="36" height="36" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"></circle><line x1="15" y1="9" x2="9" y2="15"></line><line x1="9" y1="9" x2="15" y2="15"></line></svg>
    </div>
    <h1>Payment Cancelled</h1>
    <p>The checkout process was cancelled. No charges were made. You may return to the app and retry.</p>
    <a href="#" class="btn" onclick="window.close(); return false;">Return</a>
  </div>
</body>
</html>
`;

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

  const url = new URL(req.url);
  const action = url.searchParams.get("action");

  // Serve success/cancel pages
  if (action === "success") {
    return new Response(successHtml, {
      headers: { ...corsHeaders, "Content-Type": "text/html" },
    });
  }
  if (action === "cancel") {
    return new Response(cancelHtml, {
      headers: { ...corsHeaders, "Content-Type": "text/html" },
    });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

    const supabaseAdmin = createClient(supabaseUrl, supabaseServiceKey);

    // 1. Authenticate user from JWT
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Missing Authorization header" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const token = authHeader.replace(/^Bearer\s+/i, "");
    const { data: { user }, error: authError } = await supabaseAdmin.auth.getUser(token);
    if (authError || !user) {
      return new Response(JSON.stringify({ error: "Invalid user token session" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // 2. Parse request parameters
    const { listing_id, shipping_address, shipping_method = "jnt", expected_item_price_cents } = await req.json();
    if (!listing_id || !shipping_address || !shipping_address.region || expected_item_price_cents === undefined) {
      return new Response(JSON.stringify({ error: "Missing listing_id, expected_item_price_cents, or shipping_address.region" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { region } = shipping_address;
    if (!["NCR", "Luzon", "Visayas", "Mindanao"].includes(region)) {
      return new Response(JSON.stringify({ error: "Invalid region. Must be NCR, Luzon, Visayas, or Mindanao." }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // 3. ATOMIC LOCK: Try to update listing to locked_until = NOW() + 10 mins
    // This uses Optimistic Concurrency Control to prevent two buyers from checking out simultaneously
    const lockedUntilStr = new Date(Date.now() + 10 * 60 * 1000).toISOString();
    const nowStr = new Date().toISOString();

    const { data: updatedListings, error: updateError } = await supabaseAdmin
      .from("listings")
      .update({ locked_until: lockedUntilStr })
      .eq("id", listing_id)
      .eq("is_sold", false)
      .or(`locked_until.is.null,locked_until.lt.${nowStr}`)
      .select("*");

    if (updateError) {
      console.error("Error acquiring lock on listing:", updateError);
      return new Response(JSON.stringify({ error: "Database error while acquiring lock" }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (!updatedListings || updatedListings.length === 0) {
      // Could not acquire lock, meaning it is either sold or another buyer is currently checking out.
      // High-Velocity System: Add this user to the silent waitlist so we can ping them if the winner abandons.
      await supabaseAdmin.from("listing_waitlists").upsert(
        { listing_id, user_id: user.id },
        { onConflict: "listing_id, user_id" }
      );

      return new Response(JSON.stringify({ error: "Another buyer is currently checking out this item." }), {
        status: 409,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const listing = updatedListings[0];

    if (listing.seller_id === user.id) {
      // Release lock since buyer is seller
      await supabaseAdmin.from("listings").update({ locked_until: null }).eq("id", listing.id);
      return new Response(JSON.stringify({ error: "You cannot buy your own listing" }), {
        status: 403,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // 4. Calculate shipping weight & lookup rate
    let shipping_fee_cents = 0;
    let shipping_name = "";

    if (shipping_method === "lalamove_api") {
      shipping_name = "Lalamove Delivery";
      
      const apiKey = Deno.env.get("LALAMOVE_API_KEY");
      const apiSecret = Deno.env.get("LALAMOVE_SECRET");
      if (!apiKey || !apiSecret) {
        throw new Error("LALAMOVE_API_KEY or LALAMOVE_SECRET is not configured in Edge functions environment.");
      }

      // Fetch the seller's profile
      const { data: sellerData, error: sellerError } = await supabaseAdmin
        .from("profiles")
        .select("shipping_address")
        .eq("id", listing.seller_id)
        .single();

      if (sellerError || !sellerData) {
        throw new Error(`Could not fetch seller profile address information: ${sellerError?.message || "Not found"}`);
      }

      const seller_address = sellerData.shipping_address;

      // Resolve coordinates and addresses for both seller and buyer
      const sellerCoord = await getCoordinatesAndAddress(seller_address, "seller");
      const buyerCoord = await getCoordinatesAndAddress(shipping_address, "buyer");

      const timestamp = new Date().getTime();
      const method = "POST";
      const path = "/v3/quotations";
      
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
      const message = `${timestamp}\r\n${method}\r\n${path}\r\n\r\n${bodyStr}`;
      
      const encoder = new TextEncoder();
      const key = await crypto.subtle.importKey("raw", encoder.encode(apiSecret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
      const signatureBuffer = await crypto.subtle.sign("HMAC", key, encoder.encode(message));
      const authorization = `hmac ${apiKey}:${timestamp}:${buf2hex(signatureBuffer)}`;

      // Determine environment endpoint (sandbox vs production)
      const isProduction = !apiKey.startsWith("pk_test_");
      const lalamoveHost = isProduction ? "https://rest.lalamove.com" : "https://rest.sandbox.lalamove.com";

      console.log(`Querying Lalamove quotation for checkout on ${lalamoveHost} (isProduction: ${isProduction})`);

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
        console.error("Lalamove Quoting Error in checkout-session:", JSON.stringify(lalaData));
        throw new Error("Lalamove Error: " + (lalaData?.message || lalaData?.error?.message || lalaRes.statusText));
      }

      const priceStr = lalaData.data.priceBreakdown.total;
      shipping_fee_cents = Math.round(parseFloat(priceStr) * 100);
    } else {
      const weight = listing.media_type === "Vinyl" ? 300 : 100;
      const { data: rateData, error: rateError } = await supabaseAdmin
        .from("shipping_rates")
        .select("rate_cents")
        .eq("region", region)
        .lte("min_weight_g", weight)
        .gt("max_weight_g", weight)
        .single();

      if (rateError || !rateData) {
        return new Response(JSON.stringify({ error: `Could not find shipping rate for ${region} at weight ${weight}g.` }), {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      shipping_fee_cents = rateData.rate_cents;
      shipping_name = "J&T Express Shipping";
    }

    // Check if there is an active accepted offer for this buyer and listing
    const { data: chatRoom } = await supabaseAdmin
      .from("chat_rooms")
      .select("id")
      .eq("listing_id", listing_id)
      .eq("buyer_id", user.id)
      .maybeSingle();

    let itemPriceCents = listing.price_cents;

    if (chatRoom) {
      const { data: activeOffer } = await supabaseAdmin
        .from("messages")
        .select("offer_amount_cents, offer_expires_at")
        .eq("room_id", chatRoom.id)
        .eq("offer_status", "accepted")
        .not("offer_amount_cents", "is", null)
        .gt("offer_expires_at", new Date().toISOString())
        .order("created_at", { ascending: false })
        .limit(1)
        .maybeSingle();

      if (activeOffer) {
        itemPriceCents = activeOffer.offer_amount_cents;
        console.log(`Applying accepted offer price: ₱${(itemPriceCents / 100).toFixed(2)}`);
      }
    }

    if (!chatRoom || itemPriceCents === listing.price_cents) {
      // If no active offer overrode the price, then the true price is listing.price_cents.
      // We must compare this to the expected price from the client.
      if (itemPriceCents !== expected_item_price_cents) {
        // Release the lock
        await supabaseAdmin.from("listings").update({ locked_until: null }).eq("id", listing.id);
        return new Response(JSON.stringify({ error: "The seller has changed the price of this item. Please refresh and try again." }), {
          status: 409,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    // Buyer-Funded Escrow: 7% of (Item + Shipping)
    const platform_fee_cents = Math.round((itemPriceCents + shipping_fee_cents) * 0.07);

    // Grand total
    const total_price_cents = itemPriceCents + shipping_fee_cents + platform_fee_cents;

    // 5. Insert order as pending
    const { data: order, error: orderError } = await supabaseAdmin
      .from("orders")
      .insert({
        buyer_id: user.id,
        seller_id: listing.seller_id,
        status: "pending_payment",
        total_price_cents,
        shipping_fee_cents,
        platform_fee_cents,
        shipping_address,
      })
      .select("id")
      .single();

    if (orderError || !order) {
      throw new Error(`Failed to create order: ${orderError?.message}`);
    }

    // 6. Link listing to the created order (listing was already locked in Step 3)
    const { error: linkError } = await supabaseAdmin
      .from("listings")
      .update({
        order_id: order.id,
      })
      .eq("id", listing.id);

    if (linkError) {
      throw new Error(`Failed to link listing to order: ${linkError.message}`);
    }

    // 7. Call Xendit Invoice creation endpoint
    let checkoutUrl = "";
    const xenditSecret = Deno.env.get("XENDIT_SECRET_KEY");
    
    if (!xenditSecret) {
      throw new Error("XENDIT_SECRET_KEY is not configured in Edge functions environment.");
    }

    if (xenditSecret === "mock_xendit_key_for_testing") {
      console.log("Using mock Xendit key: returning mock invoice.");
      checkoutUrl = `https://mock.xendit.co/checkout/mock_invoice_${order.id}`;
    } else {
      const forwardedHost = req.headers.get("x-forwarded-host");
      const forwardedProto = req.headers.get("x-forwarded-proto");
      const host = forwardedHost || url.host;
      const protocol = forwardedProto || url.protocol.replace(':', '');
      const redirectBase = `${protocol}://${host}${url.pathname}`;
      
      const payload = {
        external_id: order.id,
        amount: total_price_cents / 100,
        payer_email: user.email || "buyer@tugtog.com",
        description: `Order checkout for album "${listing.title}" on TugTog.`,
        invoice_duration: 600, // 10 minutes expiration
        success_redirect_url: `${redirectBase}?action=success`,
        failure_redirect_url: `${redirectBase}?action=cancel`,
        currency: "PHP",
        items: [
          {
            name: listing.title,
            quantity: 1,
            price: itemPriceCents / 100
          },
          ...(shipping_fee_cents > 0 ? [{
            name: shipping_name,
            quantity: 1,
            price: shipping_fee_cents / 100
          }] : []),
          {
            name: "TugTog Protection Fee (7%)",
            quantity: 1,
            price: platform_fee_cents / 100
          }
        ]
      };

      const xenditResponse = await fetch("https://api.xendit.co/v2/invoices", {
        method: "POST",
        headers: {
          "Authorization": `Basic ${btoa(xenditSecret + ":")}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify(payload)
      });

      if (!xenditResponse.ok) {
        const xenditErr = await xenditResponse.text();
        console.error("Xendit Error Details:", xenditErr);
        throw new Error(`Xendit API error: ${xenditResponse.status} - ${xenditErr}`);
      }

      const xenditResult = await xenditResponse.json();
      checkoutUrl = xenditResult.invoice_url;

      if (!checkoutUrl) {
        throw new Error("Xendit invoice creation did not return invoice_url");
      }
    }

    // Save the checkout URL to the order so it can be resumed
    await supabaseAdmin.from("orders").update({ checkout_url: checkoutUrl }).eq("id", order.id);

    if (chatRoom) {
      await supabaseAdmin.from("messages").insert({
        room_id: chatRoom.id,
        sender_id: user.id,
        content: "⏳ Buyer is completing payment via Xendit. Listing locked for 10 minutes.",
        is_system: true
      });
    }

    return new Response(JSON.stringify({ checkout_url: checkoutUrl, order_id: order.id }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });

  } catch (error: any) {
    console.error("Checkout Session Function error:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
