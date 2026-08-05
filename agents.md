# TugTog AI Agent Guidelines (AGENTS.md)

This file defines the technical stack, core workflows, and compliance rules for AI agents working on TugTog. Adhering to these rules prevents regressions, complies with third-party policies, and ensures production safety.

---

## 1. Tech Stack & Boundaries
* **Client Frontend:** Flutter (Dart) mobile marketplace client.
* **Admin Dashboard:** Standalone Web Admin Dashboard (Option B) connecting directly to Supabase.
* **Backend Database:** Supabase (PostgreSQL, Realtime, Auth, Storage, Edge Functions).
* **Escrow Engine:** Xendit API (invoices, split payments, webhooks) via Edge Functions.
* **Subscription Management:** RevenueCat SDK (App Store / Google Play IAP compliance).
* **Core Packages:** `mobile_scanner` (ML Kit barcode scanning), `http`, `hive`/`sqlite` (local queue persistence), `video_compress`.

---

## 2. Agent Workflow Cycle (Rule of 3)

```mermaid
graph TD
    A["Phase A: Plan & Validate (Rigor & Graphify)"] --> B["Phase B: Secure Development (Local-First & Vibe Security)"]
    B --> C["Phase C: Verify & Document (Test & Crosscheck)"]
```

### Phase A: Plan & Validate
1. **Requirements Validation:** If proposing a new feature or design idea, run the [collaborative-rigor](file:///Users/danielbiacan/Desktop/TugTog/.agent/skills/collaborative-rigor/SKILL.md) skill to stress-test assumptions before execution.
2. **Consult Knowledge Graph (MCP & Skills):** Always use the **Graphify MCP server** (`query_graph`, `get_node`, `shortest_path`, etc.) or the [graphify](file:///Users/danielbiacan/.gemini/config/skills/graphify/SKILL.md) skill for codebase traversal and locating files/symbols. Do not execute manual or blind recursive `grep` searches to trace structure unless MCP/skill lookups are insufficient. This keeps token usage highly efficient.
3. **Check Progress Checklist:** Read [project_crosscheck.md](file:///Users/danielbiacan/Desktop/TugTog/project_crosscheck.md) to align on what has already been built.

### Phase B: Secure Development
1. **Zero Cloud Bloat:** Develop and test all database migrations, RPCs, and Edge Functions locally using **Supabase CLI and Docker** (`supabase start`).
2. **Security Checkpoint:** Invoke the [vibe-security](file:///Users/danielbiacan/Desktop/TugTog/.agent/skills/vibe-security/SKILL.md) skill before committing database schemas, RLS policies, RPCs, or payment webhook logic.
3. **Design Guidelines:** Follow concentric corner scaling, dynamic feedback, and color rules defined in [DESIGN.md](file:///Users/danielbiacan/Desktop/TugTog/DESIGN.md).

### Phase C: Verify & Document
1. **Edge-Case Validation:** Test the implementation against the Edge-Case Matrix in [DEVELOPMENT_FLOW.md](file:///Users/danielbiacan/Desktop/TugTog/DEVELOPMENT_FLOW.md). Run `flutter analyze` and `flutter test`.
2. **Deployment Safety:** Follow production deployment guidelines, additive-only migration rules, and RPC checklists in [PRODUCTION_DEPLOYMENT.md](file:///Users/danielbiacan/Desktop/TugTog/PRODUCTION_DEPLOYMENT.md).
3. **AST Update:** Run `graphify update .` to keep the code relationship graph synchronized.
4. **Update Progress:** Change features from `⏳ PENDING` to `✅ COMPLETED` in [project_crosscheck.md](file:///Users/danielbiacan/Desktop/TugTog/project_crosscheck.md).

---

## 3. Critical Hard Constraints & Compliance (Non-Negotiables)
* **Discogs API Compliance:** Authenticate using `Authorization: Discogs token=<token>` with a non-generic `User-Agent`. Limit cold calls to **1 lookup per 1.5 seconds** via a background queue isolate.
* **Cover Art Assets:** Never download or re-host cover art in Supabase Storage. Stream directly using authenticated image proxies via Flutter's `Image.network` or `CachedNetworkImage`.
* **Dispute Video Payloads:** Enforce unboxing continuity UI prompts. Compress videos client-side to **max 15 seconds at 480p (~3MB)** before uploading to the private `disputes` storage bucket.
* **Storage Pruning:** A server-side Postgres cron job must trigger the `dispute-cleanup` Edge Function to permanently delete dispute videos **exactly 7 days** after terminal resolution.
* **Database & RLS Integrity:** Always activate RLS on new tables. Database operations that modify orders or the escrow ledger must use ACID transactions/RPCs.

---

## 4. Key CLI Commands (via Makefile)
To keep workspace management unified, **do not instruct the user to run raw command lines** (like `supabase start`, `flutter run`, or custom testing scripts) directly. Instead:
1. **Always recommend the equivalent `make` command** listed below.
2. **Explain when and why to use it** based on the current development context.

* **Start Local Dev:** `make dev`
  * *When to use:* Run when starting a local coding session. It starts the local Supabase container (db/auth/functions) and spins up the Flutter dev server.
* **Reset Database:** `make reset-db`
  * *When to use:* Run when the database schema gets out of sync, or when you want to wipe local test changes and revert to the baseline schema + seed data.
* **Test Local Flows:** `make test-lifecycle`
  * *When to use:* Run after database schema modifications or edge function changes to execute full checkout/delivery simulation tests.
* **Test Sandbox Webhooks:** `make test-payments-live` (Xendit webhook simulation) or `make test-delivery-live` (Lalamove webhook simulation)
  * *When to use:* Run when testing external API callback notifications locally using mock webhooks.
* **Deploy to Production:** `make deploy-all`
  * *When to use:* Run only after verifying all tests locally and preparing to push final database migrations and serverless edge functions to the production cloud.

---

## 5. Database Modification & Deployment Workflows

To ensure data safety, we isolate development databases from production environments using a local-first schema flow:

### 💻 Local Development (Zero Risk)
All database schema changes (tables, views, policies, functions) must first be written as files in the [supabase/migrations/](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/) directory.
* **Running/Testing Locally:** Start local Docker containers and boot the app pointing to your local DB:
  * **Command:** `make dev` (runs `flutter run --dart-define-from-file=.env` under the hood).
* **Applying Schema Changes:** Apply your migration files to the local database container:
  * **Command:** `make reset-db` (runs `supabase db reset` under the hood).

### 🚀 Production / Demo Release (Reflecting to Online DB)
Once the changes have been fully tested and you are satisfied with the state of the app and database schema:

1. **Deploy latest backend updates to the cloud:**
   Push migrations and deploy serverless Edge Functions:
   * **Command:** `make deploy-all` (which executes `supabase db push` and `supabase functions deploy` sequentially).
   * *Note:* `supabase db push` only runs migrations that have not yet been applied to the remote DB.
2. **Compile and load the app onto your connected iPhone:**
   Point the frontend app to the remote production environment:
   ```bash
   flutter run --release --dart-define-from-file=.env.production
   ```
   *(Once the app launches on your screen, you can stop the command in the terminal and unplug the cable. The app will continue running standalone).*

---

## Agent skills

### Issue tracker

Issues live in GitHub Issues (uses `gh` CLI for `deymdaniel/TugTog`). See [`docs/agents/issue-tracker.md`](file:///Users/danielbiacan/Desktop/TugTog/docs/agents/issue-tracker.md).

### Domain docs

Single-context layout (`CONTEXT.md` + `docs/adr/` at root). See [`docs/agents/domain.md`](file:///Users/danielbiacan/Desktop/TugTog/docs/agents/domain.md).
