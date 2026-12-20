# TugTog Security Hardening & User Data Safety

This document records the security safeguards implemented in Phase 5 and the operational policies required before and after production launch. See also [PRODUCTION_DEPLOYMENT.md](../PRODUCTION_DEPLOYMENT.md) for migration safety, deployment ordering, and emergency rollback runbooks.

## 1. Controls Implemented

### Client Storage & Auth Tokens
- Supabase auth sessions and PKCE code verifiers now use hardware-backed storage (`flutter_secure_storage` v10: iOS Keychain `first_unlock_this_device`, Android Keystore with `resetOnError: true`) via `SecureLocalStorage` and `SecureGotrueAsyncStorage` (`lib/core/storage/secure_auth_storage.dart`).
- Session keys are scoped per environment (`tugtog_<env>_supabase_session`).
- Corrupted keystore reads clear the entry and fall back to logged-out state instead of crash-looping startup.

### Network Transport Security
- **iOS (`ios/Runner/Info.plist`):** Removed global `NSAllowsArbitraryLoads`. All external network calls enforce strict HTTPS/TLS. Only `NSAllowsLocalNetworking` remains for local development.
- **Android:**
  - `android/app/src/main/res/xml/network_security_config.xml` enforces `cleartextTrafficPermitted="false"` globally for `staging` and `prod`.
  - `android/app/src/dev/res/xml/network_security_config.xml` permits cleartext **only** for `10.0.2.2`, `127.0.0.1`, and `localhost` in the `dev` flavor.
  - `android:allowBackup="false"` prevents cloud/ADB extraction of local app storage.

### Logging, PII Redaction & Sentry Scrubbing
- `AppLogger.redactSensitive` scrubs Bearer tokens, JWTs, API key prefixes (`xnd_`, `sk_`, `rc_`, `sbp_`), and email addresses before printing or forwarding fallback errors.
- Sentry `beforeSend` in `lib/app/bootstrap.dart` strips `user.email`, `user.ipAddress`, and redacts `event.message.formatted`.
- RevenueCat logging is gated to `LogLevel.warn` in release builds.
- Dead dev-upgrade bypass UI (`_showDevBypassDialog`, `dev_upgrade_user_to_pro` call) and Supabase Studio URLs were removed from `PremiumPaywallScreen` and `RevenueCatService`.

### Release Binary Hardening & Signing
- `android/app/build.gradle.kts` loads release signing strictly from `android/key.properties` or `ANDROID_KEYSTORE_*` environment variables, and fails fast if a `*Release` task runs with `CI=true` without signing credentials.
- Signing files (`android/key.properties`, `*.jks`, `*.keystore`, `*.p12`, `*.mobileprovision`) are gitignored.
- Staging/production release builds pass `--obfuscate --split-debug-info=build/symbols/<platform>-<env>`.

### Minimum Version & Maintenance Gate
- Added `public.app_config` table (`supabase/migrations/20260708000000_phase5_security_and_app_config.sql`) with public read-only RLS and zero client write policies.
- Client `AppVersionService` and `ForceUpdateGate` check `app_config` on launch and fail open on transient offline errors.

### Database & Edge Function Hardening (`vibe-security` Audit)
- Revoked `public`/`anon` `EXECUTE` privileges on financial RPCs (`rpc_abandon_escrow_payment`, `rpc_abandon_escrow_payment_v2`, `rpc_release_escrow_to_seller`) and re-asserted `service_role`-only access on `rpc_complete_escrow_payment`.
- Added shared `supabase/functions/_shared/security.ts` (`timingSafeEqual` and strict `isLocalSandbox`).
- Hardened:
  - `sync-subscription`: mock Pro bypass allowed only in local sandbox with mock key; returns `503` otherwise.
  - `revenuecat-webhook`: requires `REVENUECAT_WEBHOOK_TOKEN` (`500` if unset), validates via `timingSafeEqual` (`401` on mismatch), blocks event-type fallback outside local sandbox (`503`).
  - `dispute-cleanup`: enforces constant-time `Bearer <SUPABASE_SERVICE_ROLE_KEY>` check (`401` on mismatch).
  - `lalamove-quote`: requires valid Supabase user JWT (`401` if missing/invalid).
  - `checkout-webhook`: mock token allowed only in local sandbox; uses `timingSafeEqual` otherwise.
  - `lalamove-webhook`: removed personal hostname from sandbox check; uses `timingSafeEqual` for HMAC comparison.
- Registered `sync-subscription` and `revenuecat-webhook` in `supabase/config.toml`.

## 2. Pre-Release Snapshot & Backup Policy
1. **Before every production migration**, confirm an automated Supabase daily backup/snapshot exists or capture a manual schema+data snapshot via `pg_dump` (stored encrypted outside git).
2. Never apply destructive (`DROP` / `RENAME` / `ALTER TYPE`) schema changes in a single release — follow the 3-phase Expand-Migrate-Contract workflow in `PRODUCTION_DEPLOYMENT.md`.
3. Keep rollback SQL prepared at the top of every migration file (`-- ROLLBACK: ...`).

## 3. Staging Data & PII Anonymization Policy
**Staging databases must NEVER receive raw production dumps.** Any production snapshot loaded into `staging` must first pass automated PII anonymization:
- Replace `auth.users` / `profiles` emails with synthetic addresses (`user+<id>@staging.invalid`) and rotate/clear password hashes.
- Clear or randomize phone numbers and shipping addresses (`profiles.shipping_address`).
- Scrub `messages` body content and redact `disputes.video_proof_url`.
- Never copy live Xendit, Lalamove, or RevenueCat production tokens into `staging`.

## 4. Debug Symbol Upload Procedure
Release builds split symbols to `build/symbols/<platform>-<env>`:
```bash
# Example (automated in Phase 6 CI/CD)
sentry-cli debug-files upload \
  --org "$SENTRY_ORG" \
  --project "$SENTRY_PROJECT" \
  build/symbols/
```
Keep `build/symbols/` out of git and store archives as protected CI artifacts for symbolication.
