# Project Requirements Crosscheck

This report audits the TugTog codebase against the specifications outlined in [prd.md](file:///Users/danielbiacan/Desktop/TugTog/prd.md) and [AGENTS.md](file:///Users/danielbiacan/Desktop/TugTog/AGENTS.md). 

---

## 1. Relational Schema & Backend (Database & Storage)

| Feature / Requirement | Spec / Guidelines | Status | Locations |
| :--- | :--- | :---: | :--- |
| **3NF Database Structure** | Rigorous Third Normal Form for profiles, listings, orders, ledger, shipping, disputes. | ✅ COMPLETED | `20260525122229_initial_schema.sql` |
| **Row-Level Security (RLS)** | Enabled on all tables; strict direct access policies (e.g. disputes visible only to buyer, seller, admin). | ✅ COMPLETED | `20260525122229_initial_schema.sql` |
| **Auto Profile Creation** | Auth signup must trigger trigger `handle_new_user` inserting auth metadata to `profiles`. | ✅ COMPLETED | `on_auth_user_created` Postgres Trigger |
| **Storage Bucket Initialization** | Private storage bucket `disputes` created with RLS restrictions. | ✅ COMPLETED | `storage.buckets` insert policy |
| **ACID Escrow Transitions** | Relational transactions or stored procedures (RPC) to prevent ledger success on order failure. | ✅ COMPLETED | `20260526224500_checkout_and_shipping.sql` |
| **Stateless Discogs Auto-Fill** | Use proxy for stateless Discogs lookups, avoiding DB caching per TOS. | ✅ COMPLETED | `discogs-proxy`, `20260602000000_drop_cached_releases.sql` |
| **Review & Accuracy Schema** | `reviews` table with `grading_accuracy` separate from stars. | ✅ COMPLETED | `20260528182000_update_schema.sql` |
| **Favorites Table** | `favorites` table (`id`, `user_id`, `listing_id`) with owner-only access. | ✅ COMPLETED | `20260528182000_update_schema.sql` |
| **Extended Listings Schema** | Added `image_urls`, `does_skip`, `notes`, and fixed `condition_grade` constraints. | ✅ COMPLETED | `20260529130454_expand_listings.sql` |
| **Security Remediations** | Patched RPC exploits, added search_path to functions, fixed caching poisoning. | ✅ COMPLETED | `20260531000000_security_remediation.sql` |

---

## 2. Velocity Listing Systems

| Feature / Requirement | Spec / Guidelines | Status | Locations |
| :--- | :--- | :---: | :--- |
| **On-Device Barcode Scanner** | ML Kit scanning; on-device extraction; queries sequential background queue. | ✅ COMPLETED | `scan_listing_screen.dart` |
| **Pro Seller Upsell Paywall** | Blocks access to High-Velocity Bulk Listing features and batch editing workflows. | ✅ COMPLETED | `premium_paywall_screen.dart` |
| **Throttling Queue Isolate** | Sequential background isolate execution; 1.5s delay to ensure <60 requests/minute. | ✅ COMPLETED | `discogs_queue_service.dart` |
| **Queue Persistence** | Queue items stored locally (Hive) and resumed/cleared automatically on startup. | ✅ COMPLETED | `discogs_queue_service.dart` |
| **Condition Grading** | Goldmine grid (Mint, VG+, Good); explicit Play-Tested vs Visual tag requirement. | ✅ COMPLETED | `listing_form_screen.dart` |
| **Discogs Auth Headers** | Auth header (`Discogs token=<token>`) + custom non-generic `User-Agent`. | ✅ COMPLETED | `discogs_queue_service.dart` |
| **Authenticated Images** | Pass uniform auth headers directly into image loading network configurations. | ✅ COMPLETED | Various Network Image configurations |
| **Listing Image Uploads** | Upload 1-5 photos to Supabase Storage (`listing_images`) before saving to DB. | ✅ COMPLETED | `listing_form_screen.dart` |
| **High-Velocity Bulk Listing** | Multi-select queue, batch actions, glassy action bar, defaults configurator. | ✅ COMPLETED | `scan_listing_screen.dart` |

---

## 3. Marketplace Feed, Search & Escrow

| Feature / Requirement | Spec / Guidelines | Status | Locations |
| :--- | :--- | :---: | :--- |
| **Marketplace Feed & Search** | Fuzzy `pg_trgm` matching; filter by media type (All/CD/Vinyl); seller tag. | ✅ COMPLETED | `marketplace_feed_screen.dart`, `explore_screen.dart` |
| **Navigation Shell** | Floating frosted-glass navigation bar; Tab State preservation (`IndexedStack`). | ✅ COMPLETED | `main_navigation_screen.dart` |
| **Lucide Icon Pack** | Unified high-quality stroke icons across iOS and Android. | ✅ COMPLETED | `main_navigation_screen.dart` |
| **User Authentication** | Supabase Auth (Sign Up, Sign In, Sign Out) with username/email validations. | ✅ COMPLETED | `profile_screen.dart` |
| **Homepage Feeds** | Horizontal scrolling feeds: Just Dropped, Staff Picks, Browse by Genre. | ✅ COMPLETED | `marketplace_feed_screen.dart` |
| **Like/Favorite Interaction** | Liking a listing to save for later on the frontend. | ✅ COMPLETED | `listing_detail_screen.dart` |
| **Interactive Checkout Screen** | Gather shipping address inputs, query shipping rates, calculate platform commission. | ✅ COMPLETED | `checkout_screen.dart` |
| **PayMongo Escrow API** | Edge functions to create PayMongo checkout sessions, webhooks, trigger DB RPCs. | ✅ COMPLETED | `checkout-session` & `checkout-webhook` TS Functions |

---

## 4. Dispute Engine & Media Compression (Pending)

| Feature / Requirement | Spec / Guidelines | Status | Notes |
| :--- | :--- | :---: | :--- |
| **Buyer Dispute View UI** | UI for buyers to request refunds. Must enforce single-take unboxing continuity UI. | ⏳ PENDING | Not started |
| **Media Compression** | `video_compress` package to process proof videos locally (max 15s at 480p). | ⏳ PENDING | Not started |
| **Partial Refund UI** | UI for bulk sellers to offer partial refunds to buyers, bypassing full return logistics. | ⏳ PENDING | Not started |
| **Video Cleanup Edge Function** | Auto-delete script for `disputes` bucket exactly 7 days after resolution. | ⏳ PENDING | Not started |

---

## 5. Admin Dashboard, Compliance & Subscriptions (Pending)

| Feature / Requirement | Spec / Guidelines | Status | Notes |
| :--- | :--- | :---: | :--- |
| **Standalone Web Admin App** | React/Vue web app to manage `is_staff_pick`, arbitrate disputes, profile management. | ⏳ PENDING | Not started |
| **RevenueCat SDK Setup** | App Store / Google Play in-app purchases for premium monthly/annual subscriptions. | ⏳ PENDING | Not started |
| **Discogs Legal Notice** | Settings/About page must include exact legal disclaimer string as per PRD 7.0. | ⏳ PENDING | Not started |
