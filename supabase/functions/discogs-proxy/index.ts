import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.21.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "http://127.0.0.1:3000",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    // The Discogs token is required to query their API.
    // If it is missing, we use a dummy string so the function boots and returns a 401 Discogs error instead of crashing with a 500.
    const discogsToken = Deno.env.get("DISCOGS_TOKEN") || "dummy_missing_token";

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

    // 2. Parse request
    let action, barcode, query, catno, imageUrl;
    
    // Handle both GET (for images) and POST (for search)
    if (req.method === "GET") {
        const urlParams = new URL(req.url).searchParams;
        action = urlParams.get("action");
        imageUrl = urlParams.get("url");
    } else {
        const body = await req.json();
        action = body.action;
        barcode = body.barcode;
        query = body.query;
        catno = body.catno;
        imageUrl = body.imageUrl;
    }

    let searchUrl = "";
    if (action === "image" && imageUrl) {
        // Proxy the image request to Discogs
        const imgRes = await fetch(imageUrl, {
            headers: {
                "Authorization": `Discogs token=${discogsToken}`,
                "User-Agent": "TugTogMobile/1.0.0 (+http://github.com/deymdaniel/TugTog)"
            }
        });
        if (!imgRes.ok) throw new Error(`Discogs image fetch failed: ${imgRes.status}`);
        
        return new Response(imgRes.body, {
            status: 200,
            headers: {
                ...corsHeaders,
                "Content-Type": imgRes.headers.get("Content-Type") || "image/jpeg",
                "Cache-Control": "public, max-age=86400"
            }
        });
    } else if (action === "search_barcode" && barcode) {
        searchUrl = `https://api.discogs.com/database/search?barcode=${encodeURIComponent(barcode)}&type=release`;
    } else if (action === "search_query" && query) {
        searchUrl = `https://api.discogs.com/database/search?q=${encodeURIComponent(query)}&type=release`;
    } else if (action === "search_catno" && catno) {
        searchUrl = `https://api.discogs.com/database/search?catno=${encodeURIComponent(catno)}&type=release`;
    } else {
        return new Response(JSON.stringify({ error: "Invalid action or missing parameters" }), {
            status: 400,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
    }

    // 3. Call Discogs API
    const discogsHeaders = {
        "Authorization": `Discogs token=${discogsToken}`,
        "User-Agent": "TugTogMobile/1.0.0 (+http://github.com/deymdaniel/TugTog)"
    };

    const response = await fetch(searchUrl, { headers: discogsHeaders });

    if (!response.ok) {
        throw new Error(`Discogs API returned ${response.status}`);
    }

    const data = await response.json();
    const results = data.results || [];
    
    // 4. Enrich first result with full release and master details
    if (results.length > 0 && results[0].id) {
      try {
        const releaseId = results[0].id;
        const releaseUrl = `https://api.discogs.com/releases/${releaseId}`;
        const releaseRes = await fetch(releaseUrl, { headers: discogsHeaders });
        
        let mergedGenres = results[0].genre || [];
        let mergedStyles = results[0].style || [];
        
        if (releaseRes.ok) {
          const releaseData = await releaseRes.json();
          
          if (releaseData.genres) mergedGenres = releaseData.genres;
          if (releaseData.styles) mergedStyles = releaseData.styles;
          
          // Enrich format data for media type detection (only available on specific releases)
          if (releaseData.formats) {
            results[0].format = releaseData.formats.flatMap(
              (f: any) => [f.name, ...(f.descriptions || [])]
            );
          }
          
          // 5. Fetch Master release for exhaustive styles/genres (individual releases often truncate them)
          const masterId = releaseData.master_id || results[0].master_id;
          if (masterId) {
            const masterUrl = `https://api.discogs.com/masters/${masterId}`;
            const masterRes = await fetch(masterUrl, { headers: discogsHeaders });
            if (masterRes.ok) {
               const masterData = await masterRes.json();
               if (masterData.genres && masterData.genres.length > 0) mergedGenres = masterData.genres;
               if (masterData.styles && masterData.styles.length > 0) mergedStyles = masterData.styles;
            }
          }
        }
        
        results[0].genre = mergedGenres;
        results[0].style = mergedStyles;
      } catch (_enrichErr) {
        // Non-fatal: proceed with search-only data if release/master fetch fails
        console.warn("Release enrichment failed, using search data only:", _enrichErr);
      }
    }

    // Note: We no longer cache results to comply with Discogs TOS.
    // The data is returned directly to the client.

    return new Response(JSON.stringify({ results: data.results, pagination: data.pagination }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });

  } catch (error: any) {
    console.error("Discogs Proxy Error:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
