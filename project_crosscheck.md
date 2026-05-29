# Project Requirements Crosscheck

This report audits the TugTog codebase against the specifications outlined in [prd.md](file:///Users/danielbiacan/Desktop/TugTog/prd.md) and [AGENTS.md](file:///Users/danielbiacan/Desktop/TugTog/AGENTS.md). 

---

## 1. Relational Schema & Backend (Database & Storage)

| Requirement | Spec / Guidelines | Status | Files / Table Locations |
| :--- | :--- | :---: | :--- |
| **3NF Database Structure** | Rigorous Third Normal Form for profiles, listings, orders, ledger, shipping, disputes. | **COMPLETED** | [20260525122229_initial_schema.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260525122229_initial_schema.sql) |
| **Row-Level Security (RLS)** | Enabled on all tables; strict direct access policies (e.g. disputes visible only to buyer, seller, admin). | **COMPLETED** | [20260525122229_initial_schema.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260525122229_initial_schema.sql) |
| **Auto Profile Creation** | Auth signup must trigger trigger `handle_new_user` inserting auth metadata to `profiles`. | **COMPLETED** | `on_auth_user_created` Postgres Trigger |
| **Storage Bucket Initialization** | Private storage bucket `disputes` created with RLS restrictions. | **COMPLETED** | `storage.buckets` insert policy |
| **ACID Escrow Transitions** | Relational transactions or stored procedures (RPC) to prevent ledger success on order failure. | **COMPLETED** | [20260526224500_checkout_and_shipping.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260526224500_checkout_and_shipping.sql) |
| **Global Metadata Caching** | `cached_releases` table to save Discogs metadata. | **COMPLETED** | [20260528182000_update_schema.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260528182000_update_schema.sql) |
| **Review & Accuracy Schema** | `reviews` table with `grading_accuracy` separate from stars. | **COMPLETED** | [20260528182000_update_schema.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260528182000_update_schema.sql) |
| **Favorites Table** | `favorites` table (`id`, `user_id`, `listing_id`) with owner-only access. | **COMPLETED** | [20260528182000_update_schema.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260528182000_update_schema.sql) |

---

## 2. Velocity Listing Systems

| Feature / Flow | Spec / Guidelines | Status | Component Locations |
| :--- | :--- | :---: | :--- |
| **On-Device Barcode Scanner** | ML Kit scanning; on-device extraction; queries sequential background queue. | **COMPLETED** | [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart) |
| **AI Spine OCR Scanner** | Gallery/Camera capture; base64 to `spine-ocr` Edge function; parsing; queue search. | **COMPLETED** | [spine_ocr_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/spine_ocr_screen.dart) |
| **Pro Seller Upsell Paywall** | Free allowance of 3 spine scans per month; blocks scans and prompts upsell. | **COMPLETED** | [premium_paywall_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/premium_paywall_screen.dart) |
| **Throttling Queue Isolate** | Sequential background isolate execution; 1.5s delay to ensure <60 requests/minute. | **COMPLETED** | [discogs_queue_service.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/services/discogs_queue_service.dart) |
| **Queue Persistence** | Queue items stored locally (Hive) and resumed/cleared automatically on startup. | **COMPLETED** | [discogs_queue_service.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/services/discogs_queue_service.dart) |
| **Condition Grading** | Goldmine grid (Mint, VG+, Good); explicit Play-Tested vs Visual tag requirement. | **COMPLETED** | [listing_form_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/listing_form_screen.dart) |
| **Discogs Auth Headers** | Auth header (`Discogs token=<token>`) + custom non-generic `User-Agent`. | **COMPLETED** | [discogs_queue_service.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/services/discogs_queue_service.dart) |
| **Authenticated Images** | Pass uniform auth headers directly into image loading network configurations. | **COMPLETED** | Network image configurations in `listing_form_screen.dart`, `spine_ocr_screen.dart`, `marketplace_feed_screen.dart`, and `listing_detail_screen.dart` |

---

## 3. Marketplace Feed & Navigation

| Feature / Flow | Spec / Guidelines | Status | Component Locations |
| :--- | :--- | :---: | :--- |
| **Marketplace Feed** | Search by title/artist; filter by media type (All/CD/Vinyl); seller tag. | **COMPLETED** | [marketplace_feed_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/marketplace_feed_screen.dart) |
| **Navigation Shell** | Floating frosted-glass navigation bar; Tab State preservation (`IndexedStack`). | **COMPLETED** | [main_navigation_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/main_navigation_screen.dart) |
| **Lucide Icon Pack** | Unified high-quality stroke icons across iOS and Android. | **COMPLETED** | [main_navigation_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/main_navigation_screen.dart) |
| **User Authentication** | Supabase Auth (Sign Up, Sign In, Sign Out) with username/email validations. | **COMPLETED** | [profile_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/profile_screen.dart) |
| **Homepage Feeds** | Horizontal scrolling feeds: Just Dropped, Staff Picks, Browse by Genre. No recommendation algorithm. | **COMPLETED** | [marketplace_feed_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/marketplace_feed_screen.dart) |
| **Like/Favorite Interaction** | Liking a listing to save for later on the frontend. | **COMPLETED** | [marketplace_feed_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/marketplace_feed_screen.dart) and [listing_detail_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/listing_detail_screen.dart) |
| **Interactive Checkout Screen** | Gather shipping address inputs, query J&T shipping rates, calculate platform commission (5%). | **COMPLETED** | [checkout_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/checkout_screen.dart) |
| **PayMongo Escrow Integration** | Edge functions to create PayMongo checkout sessions, handle webhook payments, freeze escrow, trigger database RPC updates. | **COMPLETED** | [checkout-session](file:///Users/danielbiacan/Desktop/TugTog/supabase/functions/checkout-session/index.ts) and [checkout-webhook](file:///Users/danielbiacan/Desktop/TugTog/supabase/functions/checkout-webhook/index.ts) |

---

## 4. Pending System Roadmap (What We Still Need to Build)

The following components represent the next steps for complete PRD compliance:

### Phase A.5: Deferred Listing Backend Logistics
1. **Pending Database Schema Updates (`listings` table): (COMPLETED)**
   - Fixed `condition_grade` constraint to support all Goldmine standards.
   - Added `image_urls` (TEXT[]) to replace `cover_art_url` and support up to 5 images.
   - Added `does_skip` (Boolean, nullable) to track if play-tested CDs skip.
   - Added `notes` (Text, nullable) for additional seller notes.
2. **Pending Storage Upload Logic:**
   - The `Listing Details` page allows users to pick up to 5 photos, but the upload logic to Supabase Storage is missing.
   - We need to configure a `listing_images` Supabase Storage bucket.
   - Implement an upload loop in `_publishListing` to upload local `XFile` images, retrieve public URLs, and save them to the `image_urls` column before database insertion.

### Phase B: Dispute Engine & Media Compression
1. **Buyer Dispute Detail View:**
   - UI for buyers to request refunds/disputes.
   - **Unboxing Continuity UI**: Enforce single-take unboxing continuity video workflow instructions before upload.
2. **Media Compression Integration:**
   - Integrate `video_compress` package to process proof videos locally on-device.
   - Target strict parameters (**max 15 seconds at 480p resolution**) before initiating uploads to the private `disputes` Supabase Storage bucket.
3. **Partial Refund negotiation:**
   - UI for bulk sellers to offer partial refunds to buyers, bypassing full return logistics.
4. **Dispute Video Cleanup Edge Function:**
   - Automated Edge Function script to permanently delete dispute video files from Supabase Storage exactly 7 days after terminal resolution.

### Phase C: Standalone Admin Web Dashboard & RevenueCat IAP
1. **Standalone Admin Web Dashboard (Option B):**
   - Web application connecting to Supabase to manage `is_staff_pick` flags on listings.
   - Dispute arbitration panel to review single-take unboxing continuity videos.
   - User profile management, multi-channel bulk store sync monitoring, and transaction analytics.
2. **RevenueCat SDK Setup:**
   - App Store / Google Play in-app purchases for premium monthly/annual subscriptions.
