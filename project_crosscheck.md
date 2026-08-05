# TugTog Project Progress Checklist

This checklist tracks the implementation status of features and systems defined in [prd.md](file:///Users/danielbiacan/Desktop/TugTog/prd.md) and [agents.md](file:///Users/danielbiacan/Desktop/TugTog/agents.md).

---

## 1. Database & Relational Backend (Supabase & Postgres)

- `[x]` **3NF Relational Structure**: Normalized tables for `profiles`, `listings`, `orders`, `escrow_ledger`, `shipping_rates`, `reviews`, `favorites` to eliminate redundancy.
  - *Location*: [20260525122229_initial_schema.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260525122229_initial_schema.sql), [20260528182000_update_schema.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260528182000_update_schema.sql)
- `[x]` **Row-Level Security (RLS)**: Policies enabled on all tables; direct data access is restricted (e.g., profiles/favorites owned check, disputes visible only to buyer, seller, admin).
  - *Location*: Migration scripts RLS commands.
- `[x]` **Auto Profile Creation**: Trigger `handle_new_user` on auth signups to insert metadata to public `profiles`.
  - *Location*: [20260525122229_initial_schema.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260525122229_initial_schema.sql)
- `[x]` **Storage Bucket Initializations**:
  - `[x]` Private `disputes` storage bucket with custom access rules.
  - `[x]` Public `listing_images` storage bucket.
  - *Location*: [20260530144000_listing_images_storage.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260530144000_listing_images_storage.sql)
- `[x]` **ACID Stored Procedures (RPC)**: Stored procedures handling financial updates and transitions so order status updates and ledger logging succeed or fail as a single transaction.
  - *Location*: [20260526224500_checkout_and_shipping.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260526224500_checkout_and_shipping.sql)
- `[x]` **Decentralized MusicBrainz Cache Engine**: Built a client-side metadata fetcher caching directly to a locked Supabase `musicbrainz_cache` table to bypass Edge Function timeouts and eliminate centralized rate-limiting.
  - *Location*: [metadata_engine_service.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/services/metadata_engine_service.dart), [20260614052924_add_musicbrainz_cache.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260614052924_add_musicbrainz_cache.sql)
- `[x]` **Reviews Accuracy Schema**: Numeric `grading_accuracy` separate from standard star ratings to monitor seller condition grading consistency.
  - *Location*: [20260528182000_update_schema.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260528182000_update_schema.sql)
- [x] **Security Hardening**: Fixed RPC search_path vulnerabilities, SQL injection checks, environment isolation, closed order/dispute UPDATE escalation vectors, and self-interaction restrictions (buying own items, self-favoriting, self-reviewing, self-following).
  - *Location*: [20260531000000_security_remediation.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260531000000_security_remediation.sql), [20260603000000_security_audit_fixes.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260603000000_security_audit_fixes.sql), [20260604000001_security_audit_self_interaction.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260604000001_security_audit_self_interaction.sql)
- [x] **Chat & Messaging Schema Setup**: Created `chat_rooms` and `messages` tables, triggers for updating room updated_at timestamps, security check triggers, and robust Row-Level Security (RLS) policies.
  - *Location*: [20260604154100_add_chat_and_messaging.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260604154100_add_chat_and_messaging.sql)
- `[x]` **Dispute Video Expiry Script**: Edge Function scheduled to permanently delete dispute video files from `disputes` storage bucket exactly 7 days after dispute reaches terminal resolution.
  - *Location*: [dispute-cleanup Edge Function](file:///Users/danielbiacan/Desktop/TugTog/supabase/functions/dispute-cleanup/index.ts), [20260607000000_dispute_cleanup_cron.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260607000000_dispute_cleanup_cron.sql)

---

## 2. Velocity Listing & Quality Grading Systems

- `[x]` **On-Device Barcode Scanner**: Integrates `mobile_scanner` (Google ML Kit) to extract barcodes on-device without cloud costs. Upgraded with tactile haptic pulse confirmation, green reticle flash confirmation, constrained viewports (`scanWindow`), high-speed smart debouncing (2.0s duplicate lock, 0s spacing for different items), floating camera flashlight/zoom overlays, and polished queue cards supporting slide-to-dismiss gestures and Peso currency formatting.
  - *Location*: [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart)
- `[x]` **Media Format Auto-Detect**: Parses Discogs `format` array during barcode scans to identify CD vs Vinyl automatically, providing visual UI badges and an override dropdown.
  - *Location*: [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart), [listing_form_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/listing_form_screen.dart)
- `[x]` **Throttling Queue Isolate**: Sequenced background queues limiting Discogs cold lookups to 1 query per 1.5 seconds to avoid exceeding the 60 requests/minute API limit.
  - *Location*: `discogs_queue_service.dart`
- `[x]` **Local Queue Persistence**: Sync queue stored in local database/Hive, persisting across application restarts.
  - *Location*: `discogs_queue_service.dart`
- `[x]` **Discogs API Compliance**: Passes authenticated header `Authorization: Discogs token=<token>` and explicit user agent.
  - *Location*: `discogs_queue_service.dart` and `discogs-proxy` edge function.
- `[x]` **Streamed Image Assets**: Cover art streamed securely from Discogs via proxy headers rather than stored locally inside Supabase buckets.
  - *Location*: Various UI image loader widgets passing required auth headers.
- `[x]` **Unified Condition Grading**: Tap-grid selector based on Goldmine Standard (Mint, VG+, Good).
  - *Location*: [listing_form_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/listing_form_screen.dart), [scan_defaults_configurator.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/scan_defaults_configurator.dart)
- `[x]` **Forced grading tag**: Mandatory toggle indicating whether the item was "Play-Tested" or "Visual Grade Only".
  - *Location*: [listing_form_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/listing_form_screen.dart), [scan_defaults_configurator.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/scan_defaults_configurator.dart)
- `[x]` **Multi-photo Uploads**: Support for uploading 1–5 actual photos to the public `listing_images` bucket before publishing.
  - *Location*: [listing_form_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/listing_form_screen.dart)
- `[x]` **High-Velocity Bulk Listing**: Multi-select scan queue, batch metadata edits (price, condition grade, testing tags), glassmorphism action bar, and scan-defaults configurator to list multiple records instantly.
  - *Location*: [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart), [scan_defaults_configurator.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/scan_defaults_configurator.dart)
- `[x]` **Pro Seller Paywall**: Restricts bulk scanning and quick list features to subscribed/pro tier users.
  - *Location*: [premium_paywall_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/premium_paywall_screen.dart)
- `[x]` **Multi-Copy Grouping & Splitting**: Pro-tier sellers can auto-group duplicate barcode scans (based on matching price/condition defaults) and manually split stacked items in the queue.
  - *Location*: [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart), [queue_item_card.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/queue_item_card.dart), [scan_defaults.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/models/scan_defaults.dart)
- `[x]` **Scanner Page Quantity Counters**: Updated queue list headers and submit button to display total copy quantities across items instead of raw card length counts.
  - *Location*: [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart), [listing_quantity_test.dart](file:///Users/danielbiacan/Desktop/TugTog/test/listing_quantity_test.dart)
- `[x]` **Spotify-Style Collage Previews**: Replaced static folder icon in Saved Drafts sheet with a dynamic collage showing up to 4 most recently scanned cover arts or custom images.
  - *Location*: [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart), [collage_preview_test.dart](file:///Users/danielbiacan/Desktop/TugTog/test/collage_preview_test.dart)
- `[x]` **Deepened Scan Queue Engine Module**: Extracted queue state, barcode debouncing, multi-copy auto-grouping/splitting, atomic batch mutations, and transparent auto-persistence into a deep `ScanQueueEngine` module and strongly-typed `ScanQueueItem` domain model.
  - *Location*: [scan_queue_engine.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/services/scan_queue_engine.dart), [scan_queue_item.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/models/scan_queue_item.dart), [scan_queue_engine_test.dart](file:///Users/danielbiacan/Desktop/TugTog/test/scan_queue_engine_test.dart)

---

## 3. Secure Escrow & Shipping Systems

- `[x]` **Xendit Payment Integration**: Checkout invoice creation and webhook handlers routing transactions via GCash/Maya/Card.
  - *Location*: [checkout-session Edge Function](file:///Users/danielbiacan/Desktop/TugTog/supabase/functions/checkout-session), [checkout-webhook Edge Function](file:///Users/danielbiacan/Desktop/TugTog/supabase/functions/checkout-webhook)
- `[x]` **J&T Express Shipping Matrix**: Weight-based local courier pricing calculation (computed at checkout based on weight brackets and shipping regions).
  - *Location*: [checkout_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/checkout_screen.dart)
- `[x]` **Checkout Anti-Bait-and-Switch UI**: Real-time Supabase subscription instantly blocks checkout and alerts the buyer if the seller changes the listing price while they are on the checkout screen.
  - *Location*: [checkout_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/checkout_screen.dart)
- `[x]` **Checkout UI/UX Standardization**: Standardized input fields (OutlineInputBorder, 16.0 radius, filled color matching dark/light themes) following `DESIGN.md`. Removed manual region zone dropdown in favor of automated background mapping based on province names.
  - *Location*: [checkout_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/checkout_screen.dart)
- `[x]` **Inbox UI & Order List Segregation (Sales vs Purchases)**. Option A ("Buyer-Funded Escrow"). Shipping fees bypass escrow, reducing platform tax burden on the seller, and riders are dispatched securely from the Edge Function (`dispatch-lalamove`).
  - *Location*: [chat_inbox_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/chat_inbox_screen.dart), [chat_room_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/chat_room_screen.dart)
- [x] Buyer Escrow Release UI: "Order Received" button allowing the buyer to formally accept the item and transition the order to `completed`.
  - *Location*: [dispatch-lalamove Edge Function](file:///Users/danielbiacan/Desktop/TugTog/supabase/functions/dispatch-lalamove), [order_status_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/order_status_screen.dart)
- `[x]` **Anti-Fraud Unboxing Continuity UI**: UI prompts showing video specifications to enforce single-take unboxing continuity proof before allowing disputes to proceed.
  - *Location*: [order_status_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/order_status_screen.dart), [dispute_bottom_sheet.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/dispute_bottom_sheet.dart)
- `[x]` **Client-Side Media Compression**: Integrating `video_compress` to compress buyer dispute videos locally to max 15 seconds at 480p resolution (~3MB max) before uploading.
  - *Location*: [dispute_bottom_sheet.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/dispute_bottom_sheet.dart)
- `[x]` **Buyer Dispute View UI**: Complete dispute submittal form and progress tracker.
  - *Location*: [dispute_bottom_sheet.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/dispute_bottom_sheet.dart)
- `[ ]` **Future J&T Integration Schema Evolution**: Add `shipping_method` column to `orders` (with a default of `'lalamove_api'` for backwards compatibility) and conditionally render order status UI for generating waybills vs dispatching riders. *Strategy:* Safe to integrate post-launch because adding a column with a default value does not break existing production rows. The `order_status_screen` has been modularized and uses `courier_name`, so it is ready to handle different couriers dynamically.
  - *Location*: ⏳ PENDING
- `[ ]` **Seller Partial Refund Interface**: Form for bulk sellers to propose and send partial refunds through the PayMongo escrow split.
  - *Location*: ⏳ PENDING
- `[x]` **Modular Transaction Status Screen**: Rebuilt `order_status_screen.dart` to use a dynamic scrolling pill stepper, a detailed Order Summary panel (items + fee breakdown), and state-specific widgets (`phase_pending_payment`, `phase_paid_escrow`, `phase_shipped`, `phase_delivered`, `phase_terminal`) for maintainability and future courier extensions.
  - *Location*: `lib/widgets/order_status/`
- `[x]` **Deep Link Manifests Registration & Handler**: Registered `tugtog://` custom URI scheme in Android and iOS manifests and added `AppLinks` deep link listener in `lib/main.dart` to route payments and order status updates back to the TugTog application.
  - *Location*: [AndroidManifest.xml](file:///Users/danielbiacan/Desktop/TugTog/android/app/src/main/AndroidManifest.xml), [Info.plist](file:///Users/danielbiacan/Desktop/TugTog/ios/Runner/Info.plist), [main.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/main.dart)
- `[x]` **Webhook Tier 2 Live Setup and Verification**: Helper script to spin up ngrok, expose local endpoints, register callback URLs programmatically/manually, trigger sandbox checkout invoices, and verify database states.
  - *Location*: [test-real-webhooks.sh](file:///Users/danielbiacan/Desktop/TugTog/scripts/test-real-webhooks.sh)

---

## 4. Homepage, Feed, Search & Navigation

- `[x]` **Navigation Shell**: Floating frosted-glass navigation bar preserving tab states via `IndexedStack`.
  - *Location*: [main_navigation_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/main_navigation_screen.dart)
- `[x]` **Repeat-Tap Navigation Gestures**: Tapping active bottom navigation tab scrolls feed to top (Home, Profile, Explore) and resets filter criteria (Explore).
  - *Location*: [main_navigation_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/main_navigation_screen.dart), [marketplace_feed_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/marketplace_feed_screen.dart), [explore_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/explore_screen.dart), [profile_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/profile_screen.dart)
- `[x]` **Lucide Icon Pack**: Unified stroke iconography for all buttons, menus, and nav bars.
  - *Location*: Core widgets.
- `[x]` **Homepage Feeds**:
  - `[x]` *For You Feed*: Personalized weighted recommendation feed.
  - `[x]` *Staff Picks*: Filters listings on `is_staff_pick = true`.
  - `[x]` *Browse by Genre*: Grid indexing genre categories.
  - *Location*: [marketplace_feed_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/marketplace_feed_screen.dart)
- `[x]` **Fuzzy Search Engine**: Sanitizes punctuation and queries title, artist, genre, and notes.
  - *Location*: [explore_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/explore_screen.dart), [20260530140430_native_search.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260530140430_native_search.sql)
- `[x]` **Like/Favorite Loop**: Add listings to favorites.
  - *Location*: [item_details_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/item_details_screen.dart), [listing_card.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/listing_card.dart)
- `[x]` **Profile Page**: User profile displaying bio, active/sold listings, order history, ratings, and follower counts using glassmorphism styling.
  - *Location*: [profile_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/profile_screen.dart), [reviews_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/reviews_screen.dart)
- `[x]` **Personalized Feed, Saved Searches & Recommended Rows**: Rebuilt the Explore screen to support guest discovery views, dynamic database-synced personal Saved Searches (genres and custom keyword alerts) limited to 3 per user, and visual discovery shelves for **New Releases** (chronological drop feed) and **Recommended Sellers** (seller spotlights with listing previews).
  - *Location*: [explore_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/explore_screen.dart), [saved_search.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/models/saved_search.dart), [watchlist_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/watchlist_screen.dart), [20260707212600_rename_favorite_crates.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260707212600_rename_favorite_crates.sql)

---

## 5. Admin Dashboard & Store Synchronization

- `[ ]` **Standalone Web Admin App**: Standalone dashboard (React/Vue) connecting directly to Supabase to curation of staff picks (`is_staff_pick`), dispute video arbitrations, and account metrics.
  - *Location*: ⏳ PENDING
- `[ ]` **Multi-Channel Inventory Sync**: Unlocking real-time updates for brick-and-mortar store POS configurations.
  - *Location*: ⏳ PENDING
- `[x]` **Real-time De-listing**: Real-time listing update trigger that removes items from stock feeds upon database status changes or deletion.
  - *Location*: [20260525122229_initial_schema.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260525122229_initial_schema.sql)

---

## 6. Subscriptions, Compliance & Licensing

- `[x]` **RevenueCat SDK Setup**: In-app purchase verification for monthly/annual Pro subscriptions.
  - *Location*: [revenuecat_service.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/services/revenuecat_service.dart), [main.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/main.dart), [premium_paywall_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/premium_paywall_screen.dart)
- `[x]` **Discogs Data Attribution**: Displays data attribution adjacent to metadata fields.
  - *Location*: [item_details_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/item_details_screen.dart)
- `[x]` **Discogs Legal Disclaimer Settings Notice**: Setting up Settings page detailing required Discogs legal attribution text (PRD 7.0).
  - *Location*: [settings_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/settings_screen.dart)

---

## 7. Negotiation & In-Chat Offer System

- `[x]` **Database Migration & Schema Setup (Phase 2)**: Added offer columns to `messages`, created rules trigger `check_message_offer_rules` (3-offer cap, min 70% price floor, auto-expirations), and added pgTAP tests.
  - *Location*: [20260604161000_add_chat_offers.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260604161000_add_chat_offers.sql)
- `[x]` **Model & Service Extensions (Phase 2)**: Updated `ChatMessage` model with offer serialization and implemented offer action methods in `SupabaseService`.
  - *Location*: [chat_message.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/models/chat_message.dart), [supabase_service.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/services/supabase_service.dart)
- `[x]` **Chat Offer Bubble UI (Phase 2)**: Created `ChatOfferBubble` supporting pending, accepted, declined, expired, and retracted states with real-time countdown timer.
  - *Location*: [chat_offer_bubble.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/chat_offer_bubble.dart)
- `[x]` **Chat Room Offer Integration (Phase 2)**: Integrated the offer bubble, buyer-specific offer key, and "Make an Offer" modal bottom sheet inside the chat room.
  - *Location*: [chat_room_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/chat_room_screen.dart)
- `[x]` **Realtime Client Enablement**: Added `chat_rooms`, `messages`, and `listings` tables to the `supabase_realtime` publication to enable instant UI updates for offers, messages, and item details (price drops).
  - *Location*: [20260604170000_enable_chat_realtime.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260604170000_enable_chat_realtime.sql), [20260605125613_enable_listings_realtime.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260605125613_enable_listings_realtime.sql)
- `[x]` **Smart Offer Quota & Edit Listing**: Sellers can edit their listings directly from the details screen; price drops automatically reset the buyer's 3-offer limit securely via Postgres triggers; retracted offers do not consume quota.
- `[x]` **Checkout Integration with Offers (Phase 3)**: Modified the `checkout-session` Edge Function to securely query for active accepted offers database-side, recalculating platform fee and grand total pricing before submitting checkout to PayMongo.
  - *Location*: [checkout-session Edge Function](file:///Users/danielbiacan/Desktop/TugTog/supabase/functions/checkout-session/index.ts)
- `[x]` **Anti-Leakage Filtering & Security (Phase 4)**: Implemented robust Regex filtering on the client side to block transmission of phone numbers, payment platforms (GCash/Maya), and social media handles, paired with a permanent Chat Safety Disclaimer UI.
  - *Location*: [supabase_service.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/services/supabase_service.dart), [chat_room_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/chat_room_screen.dart)
- `[x]` **Chat Engine Upgrade & Inbox Overhaul**: Upgraded `chat_rooms` schema with `last_message` and `unread_count` columns automatically tracked via Postgres triggers. Overhauled Inbox UI with cardless edge-to-edge layout, Sliding Tab Bar (Buying vs Selling), graceful unauthenticated fallback, and pull-to-refresh functionality. Added unread notification badge to the bottom navigation bar.
  - *Location*: [20260605080306_add_chat_room_stats.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260605080306_add_chat_room_stats.sql), [chat_inbox_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/chat_inbox_screen.dart), [main_navigation_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/main_navigation_screen.dart)

---

## 8. High-Velocity Checkout & Waitlist System

- `[x]` **High-Velocity Locking**: Converted the checkout system to use atomic row locks (`locked_until`) to prevent race conditions instead of checking `is_sold`. Added a 10-minute timeout limit for the lock.
  - *Location*: [checkout-session Edge Function](file:///Users/danielbiacan/Desktop/TugTog/supabase/functions/checkout-session/index.ts)
- `[x]` **Waitlist System**: Automatically intercepts 409 errors on checkout conflicts, displays a glassmorphic unavailable dialog, and injects the losing buyer into a waitlist queue (`listing_waitlists`).
  - *Location*: [checkout_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/checkout_screen.dart)
- `[x]` **Automated Graveyard Cleanup**: Added Xendit webhook handling to detect `EXPIRED` invoices, call an RPC to clean up the abandoned order, unlock the listing, and dispatch push notifications (`in_app_notifications`) to the waitlisted users that the item is available again.
  - *Location*: [checkout-webhook Edge Function](file:///Users/danielbiacan/Desktop/TugTog/supabase/functions/checkout-webhook/index.ts)
- `[x]` **Seller Inactivity & SLA Auto-Cancel (Hybrid Approach)**: Tracks user liveness via `last_seen_at` on profiles; hides listings of sellers inactive for >30 days from feeds and search; displays glassmorphic warnings (14-29 days and 30+ days) on item details; disables checkout for 30+ days inactive sellers; and runs an hourly pg_cron job (`rpc_auto_cancel_unfulfilled_orders`) to cancel/refund paid orders unfulfilled for over 72 hours.
  - *Location*: [20260629202000_add_profile_last_seen.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260629202000_add_profile_last_seen.sql), [supabase_service.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/services/supabase_service.dart), [marketplace_feed_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/marketplace_feed_screen.dart), [explore_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/explore_screen.dart), [item_details_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/item_details_screen.dart)
- `[x]` **User Management of Payment**: Allow the buyer to cleanly cancel their order early on the app to free up the listing or resume their payment within the 10-minute window via the `cancel-order` Edge Function.
  - *Location*: [order_status_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/order_status_screen.dart), [cancel-order Edge Function](file:///Users/danielbiacan/Desktop/TugTog/supabase/functions/cancel-order/index.ts)
- `[x]` **Notification Cleanup TTL**: Create an automated Server-Side Postgres `pg_cron` job to prune `in_app_notifications` older than 30 days.
  - *Location*: [20260616160000_notification_pruning_cron.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260616160000_notification_pruning_cron.sql)

---

## 9. Identity & Authentication

- `[x]` **Forgot Password Flow**: In-App Reset using a 6-digit OTP code sent to the user's email.
  - *Location*: [forgot_password_sheet.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/forgot_password_sheet.dart), `supabase_service.dart`
- `[x]` **Terms of Service & Privacy Policy Consent**: Legal disclaimers presented and agreed to during signup.
  - *Location*: [auth_bottom_sheet.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/auth_bottom_sheet.dart)
- `[x]` **Edit Profile & Address UI/UX**: Standardized form inputs and profile edit fields following `DESIGN.md`. Integrated OSM Nominatim search autocomplete for user addresses, capturing exact coordinates (lat/lng) and mapping region zones (NCR, Luzon, Visayas, Mindanao) automatically.
  - *Location*: [edit_profile_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/edit_profile_screen.dart), [edit_profile_test.dart](file:///Users/danielbiacan/Desktop/TugTog/test/edit_profile_test.dart)
- `[ ]` **Social Login (SSO)**: Apple and Google Sign-In integration for reduced friction.
  - *Location*: ⏳ PENDING
- `[ ]` **Email Verification**: Double opt-in before allowing users to buy or sell.
  - *Location*: ⏳ PENDING
- `[ ]` **Global Sign-Out**: Option to invalidate sessions across all devices.
  - *Location*: ⏳ PENDING

---

## 10. Comprehensive Performance Hardening

- `[x]` **Concurrent Startup Service Initialization**: Parallelized Hive, Supabase, and metadata service initializations inside `lib/main.dart` using `Future.wait`.
  - *Location*: [main.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/main.dart)
- `[x]` **Database Indexes on follows Table**: Added compound unique index on follower/following columns and a single index on following column.
  - *Location*: [20260615224500_add_follows_index.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260615224500_add_follows_index.sql)
- [x] **Asset & Cover Art Caching**: Added startup SVG asset caching (`cd.svg`, `vinyl.svg`) and removed problematic `precacheImage` calls inside widget building loops to prevent main-thread rendering blocking.
  - *Location*: [main.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/main.dart), [listing_card.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/listing_card.dart)
- [x] **Reactive State Propagation**: Implemented `listingUpdates` broadcast stream in `SupabaseService` and subscribed `MarketplaceFeedScreen`, `ExploreScreen`, `ProfileScreen`, and `ItemDetailsScreen` to handle in-memory updates instantly.
  - *Location*: [supabase_service.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/services/supabase_service.dart), screens
- [x] **Scanner UI Performance Hardening**: Replaced heavy nested `ListView`s with `CustomScrollView` and slivers, restricted `MobileScanner` to 1D retail formats to save CPU, added strict memory cache constraints to queue images, and replaced heavy `SwipeBackgroundClipper` with native `secondaryBackground`.
  - *Location*: [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart), [queue_item_card.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/queue_item_card.dart)
- [x] **Scanner Lifecycle & CPU Optimization**: Capped `MobileScanner` resolution to 720p, reduced detection rate to 4Hz (250ms), and added AppLifecycle/navigation observers to aggressively pause the camera and animations whenever the screen is hidden or backgrounded, preventing device thermal throttling on iOS.
  - *Location*: [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart)
- [x] **Background Startup Initialization**: Decoupled network-based `checkAndSyncProStatus()` from synchronously blocking splash startup, allowing the app to launch instantly.
  - *Location*: [main.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/main.dart)
- [x] **Parallelized Crate Queries**: Converted sequential custom crate database lookups to load concurrently using `Future.wait`, speeding up Explore screen load times.
  - *Location*: [explore_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/explore_screen.dart)
- [x] **Density-Aware Memory Caching Limits**: Added `memCacheWidth`/`memCacheHeight`/`ResizeImage` sizing limits to all small list/inbox avatars and covers to avoid high RAM decoding and prevent Out-Of-Memory (OOM) crashes on low-end Androids.
  - *Location*: [profile_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/profile_screen.dart), [chat_inbox_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/chat_inbox_screen.dart), [chat_room_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/chat_room_screen.dart), [order_summary_panel.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/order_status/order_summary_panel.dart), [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart)
- [x] **Checkout Cover Art Caching**: Replaced `Image.network` with `CachedNetworkImage` passing proxy auth headers and caching constraints on checkout screen to prevent reloading and support secured proxies.
  - *Location*: [checkout_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/checkout_screen.dart)
- [x] **Scanner Queue Swipe Delete UI/UX Upgrade**: Added dynamic gradient reveals, animated trash scaling/rotation transitions on threshold lock, card opacity fade dissolving, locked haptic cues, and a robust "Undo" restoration capability to prevent accidental deletions.
  - *Location*: [queue_item_card.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/queue_item_card.dart), [scan_listing_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/scan_listing_screen.dart), [app_snackbar.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/app_snackbar.dart)

