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
    const paymongoSecret = Deno.env.get("PAYMONGO_SECRET_KEY") ?? "";

    if (!paymongoSecret) {
      throw new Error("PAYMONGO_SECRET_KEY is not configured in Edge functions environment.");
    }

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
    const { listing_id, shipping_address } = await req.json();
    if (!listing_id || !shipping_address || !shipping_address.region) {
      return new Response(JSON.stringify({ error: "Missing listing_id or shipping_address.region" }), {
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

    // 3. Fetch listing from database to avoid client pricing injection
    const { data: listing, error: dbError } = await supabaseAdmin
      .from("listings")
      .select("*")
      .eq("id", listing_id)
      .single();

    if (dbError || !listing) {
      return new Response(JSON.stringify({ error: "Listing not found" }), {
        status: 404,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Check if listing is already sold or locked
    const isLocked = listing.locked_until && new Date(listing.locked_until) > new Date();
    if (listing.is_sold || isLocked) {
      return new Response(JSON.stringify({ error: "Listing is already sold or locked in checkout process" }), {
        status: 409,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (listing.seller_id === user.id) {
      return new Response(JSON.stringify({ error: "You cannot buy your own listing" }), {
        status: 403,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // 4. Calculate shipping weight & lookup rate
    // CDs = 100g, Vinyls = 300g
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

    const shipping_fee_cents = rateData.rate_cents;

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

    // Platform commission is 5% of final item price (negotiated offer or listing price)
    const platform_fee_cents = Math.round(itemPriceCents * 0.05);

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

    // 6. Lock listing (expires in 30 minutes)
    const { error: updateError } = await supabaseAdmin
      .from("listings")
      .update({
        order_id: order.id,
        locked_until: new Date(Date.now() + 30 * 60 * 1000).toISOString(),
      })
      .eq("id", listing.id);

    if (updateError) {
      throw new Error(`Failed to lock listing: ${updateError.message}`);
    }

    // 7. Call PayMongo checkout session creation endpoint
    let checkoutUrl = "";
    if (paymongoSecret === "sk_test_mockkey_tugtog_development") {
      console.log("Using mock PayMongo key: returning mock checkout session.");
      checkoutUrl = `https://mock.paymongo.com/checkout/mock_session_${order.id}`;
    } else {
      const redirectBase = `${url.origin}${url.pathname}`;
      const paymongoResponse = await fetch("https://api.paymongo.com/v1/checkout_sessions", {
        method: "POST",
        headers: {
          "Authorization": `Basic ${btoa(paymongoSecret + ":")}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          data: {
            attributes: {
              cancel_url: `${redirectBase}?action=cancel`,
              success_url: `${redirectBase}?action=success`,
              payment_method_types: ["gcash", "paymaya", "card"],
              send_email_receipt: true,
              show_description: true,
              show_line_items: true,
              description: `Order checkout for album "${listing.title}" on TugTog.`,
              line_items: [
                {
                  amount: itemPriceCents,
                  currency: "PHP",
                  name: listing.title,
                  quantity: 1,
                  description: `Media: ${listing.media_type} | Artist: ${listing.artist}`
                },
                {
                  amount: shipping_fee_cents,
                  currency: "PHP",
                  name: "J&T Express Shipping",
                  quantity: 1
                },
                {
                  amount: platform_fee_cents,
                  currency: "PHP",
                  name: "TugTog Platform Commission (5%)",
                  quantity: 1
                }
              ],
              metadata: {
                order_id: order.id,
              }
            }
          }
        })
      });

      if (!paymongoResponse.ok) {
        const pmErr = await paymongoResponse.text();
        console.error("PayMongo Error Details:", pmErr);
        throw new Error(`PayMongo API error: ${paymongoResponse.status} - ${pmErr}`);
      }

      const pmResult = await paymongoResponse.json();
      checkoutUrl = pmResult.data?.attributes?.checkout_url;

      if (!checkoutUrl) {
        throw new Error("PayMongo session creation did not return checkout_url");
      }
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
