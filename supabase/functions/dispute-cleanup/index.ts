import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.44.0";
import { timingSafeEqual } from "../_shared/security.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Only allow service role invocation (pg_cron or authorized cron runner)
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
    if (!serviceRoleKey) {
      return new Response(JSON.stringify({ error: "Service role key not configured" }), {
        headers: { ...corsHeaders, "Content-Type": "application/json" },
        status: 500,
      });
    }
    const authHeader = req.headers.get('authorization') ?? '';
    if (!timingSafeEqual(authHeader, `Bearer ${serviceRoleKey}`)) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        headers: { ...corsHeaders, "Content-Type": "application/json" },
        status: 401,
      });
    }

    const supabaseAdmin = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      serviceRoleKey
    );

    // 1. Find resolved disputes older than 7 days that still have a video URL
    const sevenDaysAgo = new Date();
    sevenDaysAgo.setDate(sevenDaysAgo.getDate() - 7);

    const { data: oldDisputes, error: fetchErr } = await supabaseAdmin
      .from('disputes')
      .select('id, video_proof_url')
      .in('status', ['resolved_refunded', 'resolved_payout', 'dismissed'])
      .lt('updated_at', sevenDaysAgo.toISOString()) // Requires updated_at in disputes, assuming we added it or fallback to created_at
      .neq('video_proof_url', 'deleted_by_retention_policy');

    if (fetchErr) throw fetchErr;

    if (!oldDisputes || oldDisputes.length === 0) {
      return new Response(JSON.stringify({ message: "No old dispute videos to clean up." }), {
        headers: { ...corsHeaders, "Content-Type": "application/json" },
        status: 200,
      });
    }

    let deletedCount = 0;
    const errors = [];

    // 2. Iterate and delete files from storage
    for (const dispute of oldDisputes) {
      if (dispute.video_proof_url && dispute.video_proof_url.includes('/disputes/')) {
        try {
          // Extract file path from URL. Format is usually .../storage/v1/object/public/disputes/[order_id]/[file.mp4]
          const urlParts = dispute.video_proof_url.split('/disputes/');
          if (urlParts.length > 1) {
            const storagePath = urlParts[1];
            
            // Delete from bucket
            const { error: deleteStorageErr } = await supabaseAdmin
              .storage
              .from('disputes')
              .remove([storagePath]);

            if (deleteStorageErr) {
               console.error(`Failed to delete storage object ${storagePath}:`, deleteStorageErr);
               errors.push(`Storage: ${deleteStorageErr.message}`);
               continue;
            }

            // Update db record
            const { error: updateDbErr } = await supabaseAdmin
              .from('disputes')
              .update({ video_proof_url: 'deleted_by_retention_policy' })
              .eq('id', dispute.id);

            if (updateDbErr) {
               console.error(`Failed to update dispute ${dispute.id}:`, updateDbErr);
               errors.push(`DB Update: ${updateDbErr.message}`);
            } else {
               deletedCount++;
            }
          }
        } catch (e: any) {
          console.error(`Error processing dispute ${dispute.id}:`, e);
          errors.push(e.message);
        }
      }
    }

    return new Response(
      JSON.stringify({
        message: `Cleanup complete. Deleted ${deletedCount} videos.`,
        errors: errors.length > 0 ? errors : undefined,
      }),
      {
        headers: { ...corsHeaders, "Content-Type": "application/json" },
        status: 200,
      }
    );
  } catch (error: any) {
    console.error("dispute-cleanup error:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
      status: 400,
    });
  }
});
