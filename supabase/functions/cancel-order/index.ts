import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.21.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const supabaseAdmin = createClient(supabaseUrl, supabaseServiceKey);

    // 1. Authenticate user from JWT (vibe-security: Never trust client)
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
    const { order_id } = await req.json();
    if (!order_id) {
      return new Response(JSON.stringify({ error: "Missing order_id" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // 3. Authorize action: Check if user is the buyer and order is pending
    const { data: order, error: orderError } = await supabaseAdmin
      .from("orders")
      .select("buyer_id, status")
      .eq("id", order_id)
      .single();

    if (orderError || !order) {
      return new Response(JSON.stringify({ error: "Order not found" }), {
        status: 404,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (order.buyer_id !== user.id) {
      return new Response(JSON.stringify({ error: "Unauthorized: You are not the buyer of this order" }), {
        status: 403,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (order.status !== "pending_payment") {
      return new Response(JSON.stringify({ error: "Order cannot be cancelled as it is no longer pending payment" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // 4. Call Xendit to expire the invoice
    const xenditSecret = Deno.env.get("XENDIT_SECRET_KEY");
    
    if (!xenditSecret) {
      throw new Error("XENDIT_SECRET_KEY is not configured in Edge functions environment.");
    }

    if (xenditSecret === "mock_xendit_key_for_testing") {
      console.log("Using mock Xendit key: skipping external API cancellation.");
      // Just manually run the database cleanup since no real webhook will arrive
      const { error: rpcError } = await supabaseAdmin.rpc("rpc_abandon_escrow_payment_v2", {
        p_order_id: order_id
      });
      if (rpcError) throw rpcError;
    } else {
      // Find the invoice by external_id
      const searchRes = await fetch(`https://api.xendit.co/v2/invoices?external_id=${order_id}`, {
        method: "GET",
        headers: {
          "Authorization": `Basic ${btoa(xenditSecret + ":")}`,
          "Content-Type": "application/json",
        }
      });

      if (!searchRes.ok) {
        throw new Error("Failed to find invoice in Xendit");
      }

      const invoices = await searchRes.json();
      if (invoices.length > 0) {
        const invoiceId = invoices[0].id;
        // Expire the invoice
        const expireRes = await fetch(`https://api.xendit.co/invoices/${invoiceId}/expire!`, {
          method: "POST",
          headers: {
            "Authorization": `Basic ${btoa(xenditSecret + ":")}`,
            "Content-Type": "application/json",
          }
        });

        if (!expireRes.ok) {
          const errText = await expireRes.text();
          if (!errText.includes("EXPIRED") && !errText.includes("ALREADY_EXPIRED")) {
            throw new Error(`Failed to expire invoice in Xendit: ${errText}`);
          }
        }
        
        // Proactively clean up DB since local dev doesn't receive public webhooks without ngrok
        const { data: listingData } = await supabaseAdmin
          .from("listings")
          .select("id, title")
          .eq("order_id", order_id)
          .maybeSingle();

        const { error: rpcError } = await supabaseAdmin.rpc("rpc_abandon_escrow_payment_v2", { p_order_id: order_id });
        
        if (rpcError && !rpcError.message.includes("not in pending state")) {
          throw rpcError;
        }

        if (!rpcError && listingData) {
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
            await supabaseAdmin.from("listing_waitlists").delete().eq("listing_id", listingData.id);
          }
        }

      } else {
        // If no invoice found (weird edge case), clean up the DB safely
        await supabaseAdmin.rpc("rpc_abandon_escrow_payment_v2", { p_order_id: order_id });
      }
    }

    return new Response(JSON.stringify({ success: true, message: "Order cancelled successfully." }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });

  } catch (error: any) {
    console.error("Cancel Order Error:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
