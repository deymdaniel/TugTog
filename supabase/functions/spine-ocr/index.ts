import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.21.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-mock-vision",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function cleanOcrLines(rawLines: string[]): string[] {
  const labelWords = new Set([
    "epic", "sony", "columbia", "atlantic", "capitol", "reprise", "warner", 
    "bmg", "emi", "sire", "geffen", "interscope", "def jam", "sub pop", 
    "matador", "roadrunner", "island", "virgin", "a&m", "rca", "mca", 
    "immortal", "immortal/epic", "epic/immortal", "reprise records", 
    "warner bros", "warner bros.", "columbia records", "sony music"
  ]);

  const cleaned: string[] = [];

  for (let line of rawLines) {
    line = line.trim();

    // 1. Remove catalog number prefixes (e.g., "7567-92302-2 PANTERA" -> "PANTERA")
    const prefixRegex = /^([A-Z0-9]{2,8}-\d{4,6}-\d|[A-Z]{2,4}\s?\d{3,6}|\d{4,5}-\d{4,5}-\d)\s+/i;
    line = line.replace(prefixRegex, "").trim();

    // 2. Skip if empty or too short
    if (line.length < 3) continue;

    // 3. Skip purely numeric lines if they are not barcodes (length < 8)
    if (/^\d+$/.test(line) && line.length < 8) continue;

    // 5. Skip if matches a record label exactly
    if (labelWords.has(line.toLowerCase())) continue;

    cleaned.push(line);
  }

  return cleaned;
}


serve(async (req) => {
  // Handle CORS preflight requests
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

    console.log("DEBUG: SUPABASE_URL =", supabaseUrl);
    console.log("DEBUG: SUPABASE_ANON_KEY exists =", !!supabaseAnonKey);
    console.log("DEBUG: SUPABASE_SERVICE_ROLE_KEY exists =", !!supabaseServiceKey);


    // 1. Initialize admin client
    const supabaseAdmin = createClient(supabaseUrl, supabaseServiceKey);

    // 2. Authenticate user from the request Authorization header
    const authHeader = req.headers.get("Authorization");
    let user: any = null;

    if (authHeader) {
      try {
        const token = authHeader.replace(/^Bearer\s+/i, "");
        const { data, error: authError } = await supabaseAdmin.auth.getUser(token);
        if (authError) {
          console.error("DEBUG: authError from getUser(token):", authError);
        }
        if (data?.user) {
          user = data.user;
        }
      } catch (err) {
        console.error("Auth check failed:", err);
      }
    }

    const mockHeader = req.headers.get("x-mock-vision");
    const googleVisionKey = Deno.env.get("GOOGLE_VISION_API_KEY");

    if (!user) {
      return new Response(JSON.stringify({ error: "Invalid token or user session" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }


    // 3. Query RPC limit check
    const { data: isAllowed, error: rpcError } = await supabaseAdmin.rpc(
      "check_spine_scan_limit",
      { target_user_id: user.id }
    );

    if (rpcError) {
      throw new Error(`Limit check failed: ${rpcError.message}`);
    }

    if (!isAllowed) {
      // 402 Payment Required - signals app to display premium upsell wall
      return new Response(JSON.stringify({ error: "limit_exceeded" }), {
        status: 402,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // 4. Parse request payload (base64 image string)
    const { imageBase64 } = await req.json();
    if (!imageBase64) {
      return new Response(JSON.stringify({ error: "Missing imageBase64 payload" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // 5. Log the scan event in database
    const { error: insertError } = await supabaseAdmin
      .from("spine_scans")
      .insert({ user_id: user.id });

    if (insertError) {
      throw new Error(`Failed to log scan: ${insertError.message}`);
    }

    if (mockHeader === "true" || !googleVisionKey) {
      // Mock results simulation
      const mockSpines = [
        "Pink Floyd - Dark Side of the Moon",
        "Radiohead - OK Computer",
        "Nirvana - Nevermind",
        "Daft Punk - Discovery",
        "The Beatles - Abbey Road",
        "Led Zeppelin - Led Zeppelin IV",
        "Fleetwood Mac - Rumours",
        "Michael Jackson - Thriller",
        "Amy Winehouse - Back to Black",
        "Miles Davis - Kind of Blue",
      ];
      // Randomly return between 4 and 8 items
      const numSpines = 4 + Math.floor(Math.random() * 5);
      const detectedSpines = mockSpines.slice(0, numSpines);

      return new Response(JSON.stringify({ spines: detectedSpines, mock: true }), {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // 7. Make call to Google Cloud Vision Text Detection API
    const visionUrl = `https://vision.googleapis.com/v1/images:annotate?key=${googleVisionKey}`;
    const visionResponse = await fetch(visionUrl, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        requests: [
          {
            image: { content: imageBase64 },
            features: [{ type: "TEXT_DETECTION" }],
          },
        ],
      }),
    });

    if (!visionResponse.ok) {
      const errorText = await visionResponse.text();
      throw new Error(`Google Vision API responded with ${visionResponse.status}: ${errorText}`);
    }

    const visionResult = await visionResponse.json();
    const textAnnotations = visionResult.responses?.[0]?.textAnnotations;
    
    // Extract individual lines from text annotations description
    const fullText = textAnnotations?.[0]?.description ?? "";
    const rawLines = fullText.split("\n");
    const lines = cleanOcrLines(rawLines);

    return new Response(JSON.stringify({ spines: lines, mock: false }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });

  } catch (error: any) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
