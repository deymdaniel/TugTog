import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const discogsToken = Deno.env.get("DISCOGS_TOKEN") ?? "";

    if (!discogsToken) {
      throw new Error('Missing DISCOGS_TOKEN');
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

    // 2. Parse request parameters based on GET or POST methods
    let action = "search_barcode";
    let barcode = "";
    let imageUrl = "";

    if (req.method === "GET") {
      const urlParams = new URL(req.url).searchParams;
      action = urlParams.get("action") || "search_barcode";
      barcode = urlParams.get("barcode") || "";
      imageUrl = urlParams.get("url") || "";
    } else {
      const body = await req.json().catch(() => ({}));
      action = body.action || "search_barcode";
      barcode = body.barcode || "";
      imageUrl = body.imageUrl || body.url || "";
    }

    // 3. Handle action=image proxying
    if (action === "image" && imageUrl) {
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
    }

    // 4. Handle search_barcode fallback
    if (!barcode) {
      return new Response(JSON.stringify({ error: 'Barcode required' }), {
        status: 400,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    const url = `https://api.discogs.com/database/search?barcode=${barcode}&type=release`;
    const discogsRes = await fetch(url, {
      headers: {
        'Authorization': `Discogs token=${discogsToken}`,
        'User-Agent': 'TugTogApp/1.0.0 (contact@tugtog.com)',
      },
    });

    if (!discogsRes.ok) {
      throw new Error(`Discogs API returned ${discogsRes.status}`);
    }

    const data = await discogsRes.json();
    const results = data.results || [];

    if (results.length === 0) {
      return new Response(JSON.stringify({ success: false, error: 'No results found on Discogs' }), {
        status: 404,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    const firstResult = results[0];
    
    // Discogs title is formatted as "Artist - Title"
    const titleParts = (firstResult.title || '').split(' - ');
    const artist = titleParts.length > 1 ? titleParts[0].trim() : 'Unknown Artist';
    const title = titleParts.length > 1 ? titleParts.slice(1).join(' - ').trim() : titleParts[0].trim();

    // Format fallback
    let formatName = 'Vinyl';
    if (firstResult.format && firstResult.format.includes('CD')) {
      formatName = 'CD';
    } else if (firstResult.format && firstResult.format.includes('Cassette')) {
      formatName = 'Cassette';
    }

    // Combine genre and style
    const tags = new Set<string>();
    if (firstResult.genre) firstResult.genre.forEach((g: string) => tags.add(g));
    if (firstResult.style) firstResult.style.forEach((s: string) => tags.add(s));

    const mappedData = {
      title,
      artist,
      format: formatName,
      cover_image: firstResult.cover_image,
      genre: Array.from(tags),
    };

    return new Response(JSON.stringify({
      success: true,
      data: {
        ...mappedData,
        results: [
          {
             title,
             artist,
             format: [formatName],
             cover_image: firstResult.cover_image,
             genre: Array.from(tags),
          }
        ]
      }
    }), {
      status: 200,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });

  } catch (error: any) {
    return new Response(JSON.stringify({ success: false, error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  }
});
