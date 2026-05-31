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
    const discogsToken = Deno.env.get("DISCOGS_TOKEN") ?? "";

    if (!discogsToken) {
      throw new Error("DISCOGS_TOKEN is not configured in Edge functions environment.");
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
    const response = await fetch(searchUrl, {
        headers: {
            "Authorization": `Discogs token=${discogsToken}`,
            "User-Agent": "TugTogMobile/1.0.0 (+http://github.com/deymdaniel/TugTog)"
        }
    });

    if (!response.ok) {
        throw new Error(`Discogs API returned ${response.status}`);
    }

    const data = await response.json();
    const results = data.results || [];
    
    // 4. Cache the results if barcode was used
    if (barcode && results.length > 0) {
        const topResult = results[0];
        // Split title into artist - album format (Discogs format)
        let artist = "Unknown Artist";
        let title = topResult.title;
        if (title.includes(" - ")) {
            const parts = title.split(" - ");
            artist = parts[0].trim();
            title = parts.slice(1).join(" - ").trim();
        }

        // We use service role to bypass the new restricted INSERT policy
        await supabaseAdmin.from('cached_releases').upsert({
            barcode: barcode,
            title: title,
            artist: artist,
            cover_art_url: topResult.cover_image,
            year: topResult.year ? parseInt(topResult.year) : null,
            genre: topResult.genre,
            media_format: topResult.format?.includes("CD") ? "CD" : "Vinyl",
            discogs_id: topResult.id.toString(),
            discogs_url: topResult.uri,
            last_fetched: new Date().toISOString()
        }, { onConflict: 'barcode' }).select();
    }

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
