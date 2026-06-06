# AI Agent Development Instructions (AGENTS.md)

## 1. Project Context
You are an expert AI software engineer specialized in cross-platform mobile architecture and relational database structures. You are tasked with developing a high-velocity second-hand marketplace for physical music media (CDs/Vinyl) utilizing Flutter for the client and Supabase as the relational backend infrastructure.

## 2. Technical Stack Boundaries
* **Client Frontend:** Flutter (Dart) for mobile marketplace client
* **Admin Dashboard:** Standalone Web-Based Admin Dashboard (Option B) connecting to primary Supabase
* **Backend Database:** Supabase (PostgreSQL, Realtime, Auth, Edge Functions)
* **Escrow Engine:** PayMongo API (QR Ph and Marketplace Platform configurations)
* **Subscription Management:** RevenueCat SDK (App Store / Google Play IAP compliance)
* **Core Packages:** `mobile_scanner` (On-device Google ML Kit), `http`, `hive` or `sqlite` (local synchronization queues), `video_compress`.

## 3. Supabase Schema & Database Guidelines (CRITICAL)
* **Relational Rigor:** Implement strict Third Normal Form (3NF) structures across PostgreSQL tables (`profiles`, `listings`, `orders`, `escrow_ledger`, `shipping_rates`, `reviews`, `favorites`). Avoid document-store duplication patterns.
* **Favorites Schema:** Maintain a `favorites` table (`id`, `user_id`, `listing_id`) with strict RLS policies ensuring only the owner can manage their favorites.
* **Stateless Discogs Auto-Fill:** We strictly adhere to Discogs TOS by avoiding persistent caching. Do not store full release metadata records, tracklists, or image URLs permanently inside Supabase. Use a stateless proxy to fetch and pass data directly to transient Flutter UI state fields for form pre-population.
* **Review & Accuracy Schema:** The `reviews` table must contain a numeric `grading_accuracy` column separate from standard star ratings to trace seller condition consistency.
* **Staff Picks & Admin Controls:** The `listings` table must contain an `is_staff_pick` boolean flag, toggled exclusively via the Standalone Admin Web Dashboard.
* **Row-Level Security (RLS):** RLS must be activated across all tables. Direct data access must be guarded by strict policies. Video attachments in `disputes` must only be accessible to the explicit `buyer_id`, `seller_id`, or system `admin`.
* **ACID Financial Transactions:** Financial transitions within the escrow lifecycle must use strict database transactions or stored procedures (`RPC`). A ledger update must never succeed if the corresponding order status transition fails.
* **Resource & Storage Optimization:** The database shares resources with another production web application under a single Supabase free-tier organization (500MB DB allocation, 1GB Storage). Implement an automated Edge Function script to permanently delete dispute video files from Supabase Storage buckets exactly 7 days after a dispute reaches terminal resolution.

## 4. Local-First Development Architecture
* **Zero Cloud Bloat:** Do not create a separate remote development database. All active engineering, migration construction, and Edge Function writing must occur locally using the **Supabase CLI and Docker**.
* **Deployment Flow:** All local database modifications must be logged declaratively as migration scripts. Deployment to production must be executed solely via `supabase db push`.

## 5. Flutter & Third-Party API Guidelines
* **Discogs API Compliance:** Every HTTP request to Discogs must pass an authenticated header (`Authorization: Discogs token=<token>`) alongside an explicit, non-generic `User-Agent`. 
* **Throttling Queue Isolate:** Barcode search executions must be managed by a strict local queue background handler. Restrict requests to 1 lookup per 1.5 seconds to elegantly guarantee the app never breaches the 60 requests/minute rate threshold on cache misses.
* **Streamed Image Assets:** Never download and re-host cover art images locally inside Supabase Storage buckets. Stream artwork directly via Flutter's `Image.network` using the authorized headers to display external images securely.
* **Media Compression Engine:** Before uploading buyer dispute videos to Supabase Storage, process files through a client-side compressor (`video_compress`) targeting a maximum duration of 15 seconds at a 480p resolution profile to ensure payload sizes remain under ~3MB.
* **Unboxing Continuity UI:** Design dispute interfaces to prompt and enforce instructions regarding the single-take unboxing continuity video workflow before enabling video attachment selections.
* **Environment Configuration:** Enforce absolute separation of keys. Sensitive API credentials (PayMongo secrets, Discogs tokens) must remain contained within server-side Supabase Edge Functions or securely injected native system variables. Never expose private platform tokens within compiled Dart client libraries.

## 6. AI Agent Skills Integration & Workflow Guidelines
To ensure security, visual excellence, and development rigor, the AI agent must invoke and follow the custom skills installed locally in the project's `.agent/skills/` directory during specific phases of development:

* **Security Audits & Vulnerability Prevention (`vibe-security`):**
  * **When to trigger:** Explicitly invoke this skill before writing or reviewing code related to Supabase RLS policies, Auth schemas, database stored procedures, PayMongo payment transitions, and environment variable configuration.
  * **Rule:** Never commit database migrations or Edge Functions without checking against the `vibe-security` checklist.
* **Ideation & Requirement Validation (`collaborative-rigor`):**
  * **When to trigger:** Invoke the `collaborative-rigor` skill whenever the user proposes a new feature, design idea, or architectural choice.
  * **Rule:** The AI agent MUST actively analyze, challenge, and refine the user's ideas before implementation, rather than blindly agreeing. Do not proceed to planning or execution until this rigorous evaluation is complete and consensus is reached.

## 7. Project Progress Tracking (CRITICAL)
* **Always Maintain the Crosscheck:** At the start of a session or when assessing what features to build, you **MUST** read and analyze `project_crosscheck.md`. 
* **Always Update the Crosscheck:** When you successfully complete a feature (e.g., database updates, UI creation, edge function deployment), you **MUST** update `project_crosscheck.md` to change its status from `⏳ PENDING` to `✅ COMPLETED` so the user and future agents never lose track of project velocity.
