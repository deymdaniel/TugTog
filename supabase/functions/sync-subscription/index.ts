import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.21.0";
import { isLocalSandbox } from "../_shared/security.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
};

serve(async (req) => {
  // CORS Preflight
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "No authorization header" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    const token = authHeader.replace("Bearer ", "");
    const { data: { user }, error: authError } = await supabase.auth.getUser(token);
    if (authError || !user) {
      return new Response(JSON.stringify({ error: "Unauthorized JWT" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const userId = user.id;
    const rcSecretKey = Deno.env.get("REVENUECAT_SECRET_KEY") ?? "";

    let isPro = false;

    if (!rcSecretKey || rcSecretKey === "rc_api_mock_secret_key") {
      if (isLocalSandbox(supabaseUrl) && rcSecretKey === "rc_api_mock_secret_key") {
        // Local Dev Sandbox Mode ONLY
        console.log(`[Dev Sync] Bypassing RevenueCat check for ${userId}. Setting as Pro.`);
        isPro = true;
      } else {
        console.error("[sync-subscription] REVENUECAT_SECRET_KEY is not configured in non-local environment.");
        return new Response(
          JSON.stringify({ error: "Subscription verification service unavailable" }),
          {
            status: 503,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          }
        );
      }
    } else {
      // Real API Call
      const response = await fetch(`https://api.revenuecat.com/v1/subscribers/${userId}`, {
        headers: {
          "Authorization": `Bearer ${rcSecretKey}`,
          "Content-Type": "application/json",
        },
      });

      if (!response.ok) {
        throw new Error(`RevenueCat GET subscriber returned status ${response.status}`);
      }

      const subscriberInfo = await response.json();
      const entitlements = subscriberInfo?.subscriber?.entitlements ?? {};

      // Check if entitlement 'TugTog Pro' is active (either lifetime/no expiration, or expiration date in future)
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

    const expectedRole = isPro ? "seller_pro" : "user";

    // Retrieve current profile role
    const { data: profile, error: profileError } = await supabase
      .from("profiles")
      .select("role")
      .eq("id", userId)
      .single();

    if (profileError) {
      console.error(`[Database Sync] Error fetching profile for ${userId}:`, profileError);
      return new Response(JSON.stringify({ error: "Profile not found" }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const currentRole = profile?.role;

    if (currentRole !== "admin" && currentRole !== expectedRole) {
      const { error: updateError } = await supabase
        .from("profiles")
        .update({ role: expectedRole })
        .eq("id", userId);

      if (updateError) {
        console.error(`[Database Sync] Error updating role for ${userId}:`, updateError);
        return new Response(JSON.stringify({ error: "Failed to update role" }), {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      console.log(`[Database Sync] Successfully updated user ${userId} from ${currentRole} to ${expectedRole}`);
    }

    return new Response(
      JSON.stringify({ success: true, role: currentRole === "admin" ? "admin" : expectedRole }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error: any) {
    console.error("[sync-subscription error]:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
