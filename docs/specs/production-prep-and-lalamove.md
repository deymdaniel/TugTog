# Spec: Production Prep, Address Autocomplete & Webhook Hardening

## Objective
Prepare the application for a secure, stable production launch by replacing mock data and sandbox workarounds with robust, validated production structures.

## Core Features & Scope

### 1. Database Schema Additions
* Add `shipping_address` (`JSONB`) and `phone` (`TEXT`) to the `profiles` table.
* Ensure row-level security (RLS) is active (already inherited via profiles policies).

### 2. Address Autocomplete Search (Flutter UI)
* Build a new `EditProfileScreen` inside `lib/screens/edit_profile_screen.dart` with input forms for Full Name, Bio, Phone, and Address.
* Integrate autocomplete search via OpenStreetMap's Nominatim API.
* Tapping a suggestion auto-fills the address fields (`street`, `city`, `province`, `postal_code`, `region`) and captures the precise `latitude` and `longitude`.
* Modify `checkout_screen.dart` to fetch the logged-in user's profile details and auto-populate the checkout forms. Add phone number validation.

### 3. Precise Lalamove Quoting & Booking (Edge Functions)
* Update `lalamove-quote` to fetch coordinates from the seller's profile and the buyer's checkout input. Query Lalamove with actual coordinate locations.
* Update `checkout-session` to calculate the delivery fee using these real coordinates.
* Update `dispatch-lalamove` to book the rider using real coordinates, contact names, and phone numbers.
* Remove hardcoded sandbox keys from all functions. Fail-safe with a 500 error if environment secrets are missing.

### 4. Lalamove Webhook Signature Verification
* Update `lalamove-webhook` to compute and verify the HMAC-SHA256 signature using `LALAMOVE_SECRET` (webhook secret). Reject unsigned or mismatched payloads.

### 5. RevenueCat Paywall Integration
* Replace the mock developer upgrade bypass in `premium_paywall_screen.dart` with actual RevenueCat SDK triggers.
* Check subscription state on app launch and update the local profile role state.

### 6. Legal and Pruning Details
* Add required Discogs attribution text to `settings_screen.dart`.
* Add a migration to prune `in_app_notifications` older than 30 days.

## Verification
* Run `supabase db reset` to verify the migration chain.
* Run `flutter test` to ensure no widget or unit test regressions.
* Test webhook logic using mock signatures in sandbox.
