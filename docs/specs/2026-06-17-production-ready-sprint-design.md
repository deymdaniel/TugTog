# Production-Ready Sprint — Design Spec

**Date**: 2026-06-17
**Goal**: Professionalize TugTog's development environment and fix critical payment/delivery integration gaps before shipping (~2 weeks to launch).
**Approach**: "Production-Ready Sprint" — balanced investment, critical paths done right, everything else lightweight.

---

## Context

TugTog is a second-hand music marketplace (CDs/Vinyl) built with Flutter + Supabase. The app has 18 screens, 8 Edge Functions, 49 migrations, and covers barcode scanning, escrow payments (Xendit), motorcycle delivery (Lalamove), in-chat offers, and more.

### Current State

- **Supabase**: 100% local development. No remote project linked. No `.env.production` file.
- **Xendit**: Checkout creates invoices correctly. Webhook handler updates DB correctly. BUT: deep links are not configured — users get stuck in the browser after paying. Webhook token mismatch in test scripts.
- **Lalamove**: API integration is technically correct (quotation → order → DB update). Sandbox has no real drivers (expected). Webhook handler covers DRIVER_ASSIGNED, COMPLETED, REJECTED/EXPIRED correctly. BUT: untestable end-to-end without ngrok.
- **Development**: No environment switching, no CI/CD, no structured testing, no domain organization. Solo developer.

### Constraints

- Free-tier Supabase (shared 500MB DB with another production app)
- Solo developer
- ~2 weeks to ship
- Xendit: development keys only (production KYC pending)
- Lalamove: has access to both sandbox and production keys, but production testing premature (address system needs hardening, no seller cashout yet)

---

## Phase 1: Environment Architecture

### Design

Two-environment system: `local` (current) + `production` (remote Supabase).

#### File Structure
```
TugTog/
├── .env                          # LOCAL dev (exists — no changes)
├── .env.production               # NEW — production Supabase + API keys
├── supabase/
│   ├── .env                      # Edge Function env for LOCAL (exists)
│   └── .env.production           # NEW — Edge Function env for PRODUCTION
```

#### Environment Switching
```bash
# Local development (default)
flutter run --dart-define-from-file=.env

# Production build
flutter run --dart-define-from-file=.env.production
```

#### `.env.production` Contents
```
SUPABASE_URL=https://<project-ref>.supabase.co
SUPABASE_ANON_KEY=<production-anon-key>
XENDIT_SECRET_KEY=xnd_production_<key>      # When KYC approved
XENDIT_WEBHOOK_TOKEN=<production-token>
DISCOGS_TOKEN=<same-token>
```

#### `supabase/.env.production` Contents
```
XENDIT_SECRET_KEY=xnd_production_<key>
XENDIT_WEBHOOK_TOKEN=<production-token>
LALAMOVE_API_KEY=<production-key>           # When ready
LALAMOVE_SECRET=<production-secret>
```

#### One-Time Production Setup
```bash
supabase link --project-ref <ref>
supabase db push
supabase functions deploy
```

#### Key Principles
- Local Supabase = development AND testing (no separate staging project)
- Production Supabase only touched during intentional deployments
- Edge Functions auto-detect environment via `SUPABASE_URL` (already implemented in `lalamove-webhook`)
- All `.env*` patterns remain gitignored

---

## Phase 2: Fix Critical Payment Return Flow

### Problem
After Xendit payment, users are stranded in the browser. The Edge Function serves static HTML with `window.close()` which doesn't work on mobile. No deep links configured.

### Solution (3 Parts)

#### Part A: Register URL Scheme

**Android** (`android/app/src/main/AndroidManifest.xml`):
```xml
<intent-filter>
  <action android:name="android.intent.action.VIEW" />
  <category android:name="android.intent.category.DEFAULT" />
  <category android:name="android.intent.category.BROWSABLE" />
  <data android:scheme="tugtog" />
</intent-filter>
```

**iOS** (`ios/Runner/Info.plist`):
```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>tugtog</string>
    </array>
    <key>CFBundleURLName</key>
    <string>com.tugtog.app</string>
  </dict>
</array>
```

#### Part B: Update Edge Function Redirects

Replace the static HTML success/failure pages in `checkout-session/index.ts` with deep link redirects:

```typescript
success_redirect_url: `tugtog://order-status?id=${orderId}&action=success`
failure_redirect_url: `tugtog://order-status?id=${orderId}&action=cancel`
```

Remove the `?action=success` and `?action=cancel` GET handlers that serve static HTML pages (lines 13-222 of the current file). They are no longer needed.

#### Part C: Deep Link Handler in Flutter

Add a deep link listener in `main.dart` that:
1. Listens for `tugtog://order-status?id=xxx&action=yyy` links via `app_links` or `uni_links` package
2. **Cold start** (app was killed): Parse the initial link during app initialization, navigate to `OrderStatusScreen(orderId: xxx)` after the auth check completes
3. **Warm resume** (app in background): Listen for incoming links via stream, navigate to `OrderStatusScreen(orderId: xxx)` if not already there
4. **Already on OrderStatusScreen**: No-op — the Realtime subscription handles the status update

**Fallback behavior**: If the deep link doesn't fire (some browsers block custom schemes), the user manually switches back to the app → they're already on OrderStatusScreen with the Realtime listener → same behavior as today, which is functional.

---

## Phase 3: Webhook Testing Harness

### Architecture: Two Tiers

#### Tier 1: Local Simulated Tests (daily, no external deps)

A single script `scripts/test-order-lifecycle.sh` that hits local Supabase Edge Functions directly:

**Test Scenarios:**
1. **Happy Path**: checkout → Xendit PAID webhook → dispatch → Lalamove DRIVER_ASSIGNED → Lalamove COMPLETED → buyer confirms → order completed
2. **Expired Payment**: checkout → wait 0s → Xendit EXPIRED webhook → order cancelled → listing unlocked → waitlist notified
3. **Buyer Cancel**: checkout → cancel-order → invoice expired → listing unlocked
4. **Lalamove Failure**: checkout → PAID → dispatch → Lalamove REJECTED webhook → order reverts to `paid_escrow`
5. **Duplicate Webhook**: PAID webhook sent twice → second is idempotent, no errors

**Design decisions:**
- Reads webhook tokens from `.env` (fixes current mismatch)
- Uses `service_role` key for setup/teardown (creating test users, listings)
- Validates DB state after each step using direct Supabase queries
- Cleans up test data after run (idempotent)

#### Tier 2: Real API Integration Tests (occasional, needs ngrok)

A streamlined script `scripts/test-real-webhooks.sh` that:
1. Starts ngrok tunnel to `localhost:54321`
2. Creates a real Xendit sandbox invoice with ngrok webhook URL
3. Outputs the payment URL for manual testing in browser
4. Waits for real webhook → validates DB update
5. Cleans up

For Lalamove: stays on sandbox (proves API auth + quotation + order creation work). Driver matching not testable in sandbox — validated via simulated Tier 1 tests.

### When to Use Each

| Tier | When | Duration | Deps |
|------|------|----------|------|
| Tier 1 | Before every deploy, after code changes | ~30 seconds | None (local Supabase) |
| Tier 2 | When changing checkout/webhook code, pre-production | ~5 minutes | ngrok |

---

## Phase 4: Development Organization System

### 6 Domains

| Domain | Scope | Key Files |
|--------|-------|-----------|
| **💰 Payments** | Xendit checkout, escrow, cancellation, waitlist | `checkout-session`, `checkout-webhook`, `cancel-order`, `checkout_screen` |
| **🚚 Delivery** | Lalamove dispatch, tracking, driver webhooks | `dispatch-lalamove`, `lalamove-webhook`, `order_status_screen` |
| **📦 Listings** | Scanning, form, editing, images, metadata | `scan_listing_screen`, `listing_form_screen`, `discogs-proxy` |
| **💬 Social** | Chat, offers, inbox, follows, reviews, notifications | `chat_room_screen`, `chat_inbox_screen`, `notifications_screen` |
| **🔐 Auth** | Login, signup, profile, password reset, settings | `auth_screen`, `edit_profile_screen`, `settings_screen` |
| **🏗️ Platform** | Environment, deployment, migrations, admin | `.env`, `config.toml`, migrations |

### Makefile Commands

```makefile
# === DEVELOPMENT ===
dev:                    # Start local Supabase + Flutter
reset-db:               # Reset local DB + re-seed

# === DOMAIN TESTS ===
test-payments:          # Tier 1 payment lifecycle
test-delivery:          # Tier 1 delivery lifecycle
test-lifecycle:         # Full order lifecycle (payments + delivery combined)

# === REAL API TESTS ===
test-payments-live:     # Tier 2 real Xendit sandbox
test-delivery-live:     # Tier 2 real Lalamove sandbox

# === DEPLOYMENT ===
deploy-check:           # Pre-deployment safety verification
deploy-db:              # supabase db push
deploy-functions:       # supabase functions deploy
deploy-all:             # deploy-check → deploy-db → deploy-functions (in order)
```

### Development Workflow (Daily)

1. Pick a domain to work on
2. `make test-<domain>` — see current state
3. Make changes
4. `make test-<domain>` — verify
5. Before deploying: `make deploy-check`
6. Update `project_crosscheck.md`

### Pre-Deployment Safety Check (`deploy-check`)

The `deploy-check` script will:
1. Verify local Supabase is running and DB is in expected state
2. Run `make test-lifecycle` (full order lifecycle)
3. Check for uncommitted migration files
4. Verify `.env.production` exists and has required keys
5. Print the deployment order reminder: DB → Edge Functions → Flutter

---

## Launch-Blocking Gaps Identified

During this research, the following gaps were identified that are **required before launch** but outside the scope of this design:

1. **Seller Cashout**: No mechanism for sellers to receive their earnings from escrow. Xendit has a Disbursements API for this.
2. **Address System Hardening**: Current OSM Nominatim-based address system needs validation to ensure Lalamove can resolve coordinates reliably.
3. **Xendit Production KYC**: Need to complete merchant verification to get production API keys.
4. **Email Verification**: Currently disabled — users should verify email before buying/selling.

These should be tracked as separate work items and prioritized for the remaining launch timeline.

---

## What This Design Does NOT Include (YAGNI)

- ❌ Separate staging Supabase project (costs $25/month)
- ❌ CI/CD pipeline (manual is fine for solo dev)
- ❌ Git branch-per-domain workflow
- ❌ Docker-based test environments
- ❌ Monorepo tooling
- ❌ State management migration (provider/riverpod/bloc)
- ❌ Code generation (freezed/json_serializable)
