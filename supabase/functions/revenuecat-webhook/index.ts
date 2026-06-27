import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.21.0";

serve(async (req) => {
  try {
    if (req.method !== "POST") {
      return new Response("Method not allowed", { status: 405 });
    }

    // Optional: Verification of token if configured
    const authHeader = req.headers.get("Authorization");
    const webhookToken = Deno.env.get("REVENUECAT_WEBHOOK_TOKEN");
    if (webhookToken && authHeader !== `Bearer ${webhookToken}`) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), { status: 401 });
    }

    const body = await req.json();
    const event = body?.event;
    if (!event) {
      return new Response(JSON.stringify({ error: "No event found" }), { status: 400 });
    }

    const userId = event.app_user_id;
    const eventType = event.type;

    console.log(`[RevenueCat Webhook] Event: ${eventType} for user: ${userId}`);

    if (userId) {
      const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
      const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
      const supabase = createClient(supabaseUrl, supabaseServiceKey);

      const rcSecretKey = Deno.env.get("REVENUECAT_SECRET_KEY") ?? "";
      let isPro = false;

      if (rcSecretKey && rcSecretKey !== "rc_api_mock_secret_key") {
        const rcRes = await fetch(`https://api.revenuecat.com/v1/subscribers/${userId}`, {
          headers: {
            "Authorization": `Bearer ${rcSecretKey}`,
            "Content-Type": "application/json",
          },
        });
        if (rcRes.ok) {
          const subscriberInfo = await rcRes.json();
          const entitlements = subscriberInfo?.subscriber?.entitlements ?? {};
          const hasProEntitlement = (entName: string) => {
            const ent = entitlements[entName];
            if (!ent) return false;
            if (ent.expires_date === null) return true;
            return new Date(ent.expires_date) > new Date();
          };
          isPro = hasProEntitlement("TugTog Pro") || 
                  hasProEntitlement("pro") || 
                  hasProEntitlement("seller_pro") || 
                  hasProEntitlement("pro_seller");
        }
      } else {
        // Fallback mapping based on event type if offline / secret key missing
        const isGrantEvent = [
          "INITIAL_PURCHASE",
          "RENEWAL",
          "SUBSCRIBER_ALIAS",
          "TRANSFER",
          "RECURRING_PRODUCT_CHANGE"
        ].includes(eventType);
        
        const isRevokeEvent = ["CANCELLATION", "EXPIRATION"].includes(eventType);

        if (isGrantEvent) {
          isPro = true;
        } else if (isRevokeEvent) {
          isPro = false;
        } else {
          const { data: profile } = await supabase
            .from("profiles")
            .select("role")
            .eq("id", userId)
            .single();
          isPro = profile?.role === "seller_pro" || profile?.role === "admin";
        }
      }

      const expectedRole = isPro ? "seller_pro" : "user";

      const { data: profile } = await supabase
        .from("profiles")
        .select("role")
        .eq("id", userId)
        .single();

      const currentRole = profile?.role;

      if (currentRole && currentRole !== "admin" && currentRole !== expectedRole) {
        await supabase
          .from("profiles")
          .update({ role: expectedRole })
          .eq("id", userId);
        console.log(`[RevenueCat Webhook] Synced user ${userId} role to: ${expectedRole}`);
      }
    }

    return new Response(JSON.stringify({ success: true }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });
  } catch (error: any) {
    console.error("[RevenueCat Webhook Error]:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
