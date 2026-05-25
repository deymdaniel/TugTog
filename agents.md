# AI Agent Development Instructions (AGENTS.md)

## 1. Project Context
You are an expert AI software engineer specialized in cross-platform mobile architecture and relational database structures. You are tasked with developing a high-velocity second-hand marketplace for physical music media (CDs/Vinyl) utilizing Flutter for the client and Supabase as the relational backend infrastructure.

## 2. Technical Stack Boundaries
* **Client Frontend:** Flutter (Dart)
* **Backend Database:** Supabase (PostgreSQL, Realtime, Auth, Edge Functions)
* **Escrow Engine:** PayMongo API (Marketplace Platform configurations)
* **Subscription Management:** RevenueCat SDK (App Store / Google Play IAP compliance)
* **Core Packages:** `mobile_scanner` (On-device Google ML Kit), `http`, `hive` or `sqlite` (local synchronization queues), `video_compress`.

## 3. Supabase Schema & Database Guidelines (CRITICAL)
* **Relational Rigor:** Implement strict Third Normal Form (3NF) structures across PostgreSQL tables (`profiles`, `listings`, `orders`, `escrow_ledger`, `shipping_rates`). Avoid document-store duplication patterns.
* **Row-Level Security (RLS):** RLS must be activated across all tables. 
    * Direct data access must be guarded by strict policies. 
    * *Example:* Video attachments in `disputes` must only be accessible to the explicit `buyer_id`, `seller_id`, or system `admin`.
* **ACID Financial Transactions:** Financial transitions within the escrow lifecycle must use strict database transactions or stored procedures (`RPC`). A ledger update must never succeed if the corresponding order status transition fails.
* **Resource Optimization:** The database shares resources with another production web application under a single Supabase free-tier organization (500MB DB allocation). Use efficient column data types, optimize constraints, and enforce aggressive clean-up routines for expired draft lists.

## 4. Local-First Development Architecture
* **Zero Cloud Bloat:** Do not create a separate remote development database. All active engineering, migration construction, and Edge Function writing must occur locally using the **Supabase CLI and Docker**.
* **Deployment Flow:** All local database modifications must be logged declaratively as migration scripts. Deployment to production must be executed solely via `supabase db push`.

## 5. Flutter & Third-Party API Guidelines
* **Discogs API Compliance:** Every HTTP request to Discogs must pass an authenticated header (`Authorization: Discogs token=<token>`) alongside an explicit, non-generic `User-Agent`. 
* **Throttling Queue Isolate:** Barcode search executions must be managed by a strict local queue background handler. Restrict requests to 1 lookup per 1.5 seconds to elegantly guarantee the app never breaches the 60 requests/minute rate threshold.
* **Authenticated Network Images:** Because Discogs blocks unauthenticated media downloads, the Flutter application must pass the uniform auth headers directly into the image loading network configurations when pulling cover artwork.
* **Media Compression Engine:** Before uploading buyer dispute videos to Supabase Storage, process files through a client-side compressor targeting a maximum duration of 15 seconds at a 480p resolution profile. This is strict to prevent exhaustion of the shared 1GB storage allocation.
* **Environment Configuration:** Enforce absolute separation of keys. Sensitive API credentials (PayMongo secrets, Discogs tokens) must remain contained within server-side Supabase Edge Functions or securely injected native system variables. Never expose private platform tokens within compiled Dart client libraries.

## 6. AI Agent Skills Integration & Workflow Guidelines
To ensure security, visual excellence, and development rigor, the AI agent must invoke and follow the custom skills installed locally in the project's `.agent/skills/` directory during specific phases of development:

* **Security Audits & Vulnerability Prevention (`vibe-security`):**
  * **When to trigger:** Explicitly invoke this skill before writing or reviewing code related to Supabase RLS policies, Auth schemas, database stored procedures, PayMongo payment transitions, and environment variable configuration.
  * **Rule:** Never commit database migrations or Edge Functions without checking against the `vibe-security` checklist.
* **Process Rigor & Planning (`superpowers`):**
  * **When to trigger:** Use the planning, debugging, and verification skills from the `superpowers` suite. Specifically:
    - Invoke `writing-plans` and `executing-plans` when handling non-trivial marketplace additions.
    - Use `systematic-debugging` when resolving issues with PayMongo integrations or Google ML Kit scanner.
    - Follow `verification-before-completion` before declaring any task done.
* **UI/UX Visual & Interactive Design (`ui-ux-pro-max`):**
  * **When to trigger:** Invoke the `ui-ux-pro-max` skill whenever building or refining the Flutter UI layouts (e.g., listing interfaces, checkout screens, spine OCR scanner upload flows).
  * **Rule:** Ensure all generated screens are verified against the UI/UX pre-delivery checklists (including minimum touch targets of 44pt, theme/contrast parity, and proper tap feedback). Run the design system generator script (`python3 .agent/skills/ui-ux-pro-max/scripts/search.py`) to align colors, typography, and animation physics.
