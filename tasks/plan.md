# Plan - Production Readiness and Lalamove Shipping Integration

This plan implements the production readiness features defined in `docs/specs/production-prep-and-lalamove.md`.

## Task List

### Phase 1: Database Foundation & Pruning

#### Task 1: Add Profile Address and Phone Fields (Migration)
* **Description:** Add `shipping_address` JSONB and `phone` TEXT columns to `profiles` table to persist location details.
* **Acceptance criteria:**
  - Column `shipping_address` added to `profiles` table.
  - Column `phone` added to `profiles` table.
  - Idempotent migration with rollback instructions.
* **Verification:**
  - Run `supabase db reset` and verify columns are present.
* **Dependencies:** None
* **Files likely touched:**
  - `supabase/migrations/20260616150000_add_profile_address_fields.sql`
* **Estimated scope:** XS

#### Task 2: Notification Pruning Cron (Migration)
* **Description:** Set up automated server-side cleaning of old `in_app_notifications` to prevent bloat.
* **Acceptance criteria:**
  - Migration script sets up pg_cron or background worker to delete `in_app_notifications` older than 30 days.
  - Idempotent migration with rollback instructions.
* **Verification:**
  - Run `supabase db reset` successfully.
* **Dependencies:** None
* **Files likely touched:**
  - `supabase/migrations/20260616160000_notification_pruning_cron.sql`
* **Estimated scope:** XS

### Phase 2: Edit Profile UI & Autocomplete

#### Task 3: Address Autocomplete & Profile Edit Screen (Flutter UI)
* **Description:** Build `EditProfileScreen` containing profile inputs and OpenStreetMap Nominatim autocomplete place search suggestions to capture precise lat/long coordinates.
* **Acceptance criteria:**
  - UI inputs for full name, bio, phone, and address details.
  - Autocomplete place search dropdown using Nominatim suggestion lookup.
  - Captures and saves formatted address string and precise coordinates to `profiles.shipping_address` and `profiles.phone`.
* **Verification:**
  - Run `dart analyze` and verify screen compiles.
  - Test place search suggestions.
* **Dependencies:** Task 1
* **Files likely touched:**
  - `lib/screens/edit_profile_screen.dart` (NEW)
  - `lib/services/supabase_service.dart`
* **Estimated scope:** M

#### Task 4: Profile & Settings UI Integration
* **Description:** Connect `EditProfileScreen` to Settings and Profile screens, and add the required Discogs legal attribution disclaimer in settings.
* **Acceptance criteria:**
  - Tapping "Edit Profile" in settings pushes `EditProfileScreen`.
  - Tapping settings wheel in profile works correctly.
  - "Discogs Data Attribution" settings tile displays the legal text: *"This application uses Discogs' API but is not affiliated with, sponsored or endorsed by Discogs. 'Discogs' is a trademark of Zink Media, LLC."*
* **Verification:**
  - Run `dart analyze` successfully.
  - Verify visually.
* **Dependencies:** Task 3
* **Files likely touched:**
  - `lib/screens/settings_screen.dart`
  - `lib/screens/profile_screen.dart`
* **Estimated scope:** S

#### Task 5: Checkout Address Auto-fill & Validation
* **Description:** Update `checkout_screen.dart` to fetch user's saved profile address/phone, auto-populating input fields, and enforce validation.
* **Acceptance criteria:**
  - Auto-fills street, city, province, zip, region, and phone if present in profile.
  - Replaces region dropdown/text field with profile region.
  - Validates phone number (must be a valid format for Lalamove).
* **Verification:**
  - Open Checkout and verify auto-fill works.
  - Run `flutter test test/explore_screen_test.dart` to verify no regressions.
* **Dependencies:** Task 3
* **Files likely touched:**
  - `lib/screens/checkout_screen.dart`
* **Estimated scope:** S

### Phase 3: Live Geocoded Quoting & Webhook Security

#### Task 6: Live Geocoded Quoting in Edge Function
* **Description:** Update `lalamove-quote` Edge Function to use actual coordinates and addresses for quoting. Remove sandbox secrets fallbacks.
* **Acceptance criteria:**
  - Reads coordinates from seller profile and buyer input.
  - Calls Nominatim geocoding as a fallback if coordinates are missing.
  - Requests Lalamove quotation using precise coordinates.
  - Throws config error if env vars are missing (no hardcoded credentials).
* **Verification:**
  - Verify locally or inspect code logic.
* **Dependencies:** Task 1
* **Files likely touched:**
  - `supabase/functions/lalamove-quote/index.ts`
* **Estimated scope:** S

#### Task 7: Precise Checkout Session Delivery Fees
* **Description:** Update `checkout-session` Edge Function to calculate live Lalamove quote based on geocoded locations instead of mock ones. Remove sandbox secrets fallbacks.
* **Acceptance criteria:**
  - Geocodes seller and buyer addresses to extract lat/long coordinates.
  - Uses these coordinates to request a live quotation and include it in payment total.
  - Throws config error if env vars are missing.
* **Verification:**
  - Verify logic, compile check.
* **Dependencies:** Task 1, Task 6
* **Files likely touched:**
  - `supabase/functions/checkout-session/index.ts`
* **Estimated scope:** S

#### Task 8: Dispatch Rider with Accurate Details
* **Description:** Update `dispatch-lalamove` Edge Function to retrieve actual delivery and pickup details (coordinates, names, phones) from database, and book Lalamove order. Remove sandbox secrets fallbacks.
* **Acceptance criteria:**
  - Fetches buyer's address coordinates and phone from order, and seller's from their profile.
  - Books rider with precise coordinates, correct contact names, and valid phones.
  - Throws config error if env vars are missing.
* **Verification:**
  - Verify logic, compile check.
* **Dependencies:** Task 1, Task 7
* **Files likely touched:**
  - `supabase/functions/dispatch-lalamove/index.ts`
* **Estimated scope:** S

#### Task 9: Webhook Signature Verification
* **Description:** Implement HMAC-SHA256 signature verification in `lalamove-webhook` using `LALAMOVE_SECRET`. Reject unsigned or mismatched payloads.
* **Acceptance criteria:**
  - Verification checks signature header against computed signature of raw request body and `LALAMOVE_SECRET`.
  - Rejects request with 401 if invalid.
* **Verification:**
  - Verify webhook signature validation logic.
* **Dependencies:** None
* **Files likely touched:**
  - `supabase/functions/lalamove-webhook/index.ts`
* **Estimated scope:** S

### Phase 4: RevenueCat Paywall Integration

#### Task 10: RevenueCat Paywall Integration
* **Description:** Connect `purchases_flutter` SDK to the paywall and initialization script to process Pro tier subscriptions securely.
* **Acceptance criteria:**
  - Tapping "Unlock Pro Seller" in `premium_paywall_screen.dart` triggers RevenueCat purchase flow.
  - Initialize RevenueCat on app start in `main.dart`.
  - Check subscription status and dynamically update local profile role state.
* **Verification:**
  - Run `dart analyze` and verify successful compilation.
* **Dependencies:** None
* **Files likely touched:**
  - `lib/screens/premium_paywall_screen.dart`
  - `lib/main.dart`
* **Estimated scope:** S
