# TugTog CI/CD Pipeline Guide

This guide documents TugTog's automated **GitHub Actions** CI/CD pipeline across **Development**, **Staging**, and **Production**, including the complete Secrets & Variables Matrix and store/branch-protection setup checklist.

## 1. Pipeline Architecture & Promotion Flow

```mermaid
flowchart LR
    PR["feature/* PR"] --> CI["pr-ci.yml\n(Read-Only Gate:\nGitleaks, Format, Analyze,\nTests, Deno Check,\nDebug Builds)"]
    CI --> DEV["develop branch"]
    DEV --> DEVCD["cd-dev.yml\n(Dev APK/IPA Artifact\n+ optional Firebase App Dist)"]
    DEV --> STG["staging / release/* branch"]
    STG --> STGCD["cd-staging.yml\n(Full Tests + Obfuscated\nPlay Internal & TestFlight)"]
    STG --> MAIN["main branch"]
    MAIN --> TAG["Signed Tag v*.*.*\nor Manual Dispatch"]
    TAG --> GATE["production Environment\nManual Human Approval"]
    GATE --> PRODCD["cd-prod.yml\n(Obfuscated Prod AAB @ 10%\n& App Store Connect IPA\n+ Sentry Symbols + GH Release)"]
```

### Workflow Summary

| Workflow | Trigger | Environment | Security Boundary | Output |
| :--- | :--- | :--- | :--- | :--- |
| `.github/workflows/pr-ci.yml` | PR → `develop`, `staging`, `main` | None | `contents: read`; **zero** secrets | Coverage report, Gitleaks scan, debug builds |
| `.github/workflows/cd-dev.yml` | Push → `develop` | `dev` | `dev` secrets only | Dev APK/IPA artifacts (+ optional Firebase App Dist) |
| `.github/workflows/cd-staging.yml` | Push → `staging`, `release/**` | `staging` | Blocks `prod` Supabase URL | Obfuscated Play Internal `.aab` & TestFlight `.ipa` |
| `.github/workflows/cd-prod.yml` | Tag `v*.*.*` or manual `workflow_dispatch` on `main` | `production` | Manual human approval + ancestor check + blocks `staging` URL | Play Prod 10% staged rollout, App Store IPA, Sentry symbols, GitHub Release |

---

## 2. Secrets & Variables Matrix

Configure secrets under **Settings → Environments → `<env>`** (never put `staging` or `production` secrets at repository scope).

### Environment Variables (Non-Secret)

| Scope | Variable Name | Example / Default | Purpose |
| :--- | :--- | :--- | :--- |
| Repository | `FLUTTER_VERSION` | `3.50.3` | Overrides pinned Flutter SDK version |
| Repository | `APPLE_TEAM_ID` | `S7728ZJ3CZ` | Apple Developer Team ID |
| Repository | `SENTRY_ORG` | `tugtog` | Sentry organization slug for symbol uploads |
| Repository | `SENTRY_PROJECT` | `tugtog-mobile` | Sentry project slug for symbol uploads |
| `staging` | `PROD_SUPABASE_URL` | `https://<prod-ref>.supabase.co` | Cross-env guard: fails Staging CD if misconfigured to Prod URL |
| `production` | `STAGING_SUPABASE_URL` | `https://<staging-ref>.supabase.co` | Cross-env guard: fails Prod CD if misconfigured to Staging URL |

### Environment Secrets

| Secret Name | `dev` | `staging` | `production` | Required | Purpose |
| :--- | :---: | :---: | :---: | :--- | :--- |
| `SUPABASE_URL` | ✅ | ✅ | ✅ | Yes | Environment Supabase project URL (`https://` enforced in staging/prod) |
| `SUPABASE_ANON_KEY` | ✅ | ✅ | ✅ | Yes | Public anon key for the environment's Supabase project |
| `REVENUECAT_API_KEY_IOS` | Optional | ✅ | ✅ | Staging/Prod | RevenueCat iOS public SDK key |
| `REVENUECAT_API_KEY_ANDROID` | Optional | ✅ | ✅ | Staging/Prod | RevenueCat Android public SDK key |
| `SENTRY_DSN` | Optional | Recommended | ✅ | **Prod** | Sentry project DSN (`https://` required in prod) |
| `SENTRY_AUTH_TOKEN` | — | Optional | Recommended | No | Enables `sentry-cli debug-files upload` |
| `ANDROID_KEYSTORE_BASE64` | Optional | ✅ | ✅ | Staging/Prod | Base64-encoded Android `.jks` upload keystore |
| `ANDROID_KEYSTORE_PASSWORD` | Optional | ✅ | ✅ | Staging/Prod | Keystore store password |
| `ANDROID_KEY_ALIAS` | Optional | ✅ | ✅ | Staging/Prod | Key alias inside keystore |
| `ANDROID_KEY_PASSWORD` | Optional | ✅ | ✅ | Staging/Prod | Private key password |
| `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` | — | Optional | ✅ | **Prod** | Raw JSON key for Google Play Developer API service account |
| `IOS_BUILD_CERTIFICATE_BASE64` | Optional | ✅ | ✅ | Staging/Prod | Base64-encoded Apple Distribution `.p12` certificate |
| `IOS_P12_PASSWORD` | Optional | ✅ | ✅ | Staging/Prod | Password protecting the `.p12` certificate |
| `IOS_PROVISIONING_PROFILE_BASE64` | Optional | ✅ | ✅ | Staging/Prod | Base64-encoded `.mobileprovision` for that flavor's bundle ID |
| `APP_STORE_CONNECT_API_KEY_ID` | — | Optional | ✅ | **Prod** | App Store Connect API Key ID |
| `APP_STORE_CONNECT_ISSUER_ID` | — | Optional | ✅ | **Prod** | App Store Connect Issuer ID (UUID) |
| `APP_STORE_CONNECT_API_PRIVATE_KEY_BASE64` | — | Optional | ✅ | **Prod** | Base64-encoded `AuthKey_<KEY_ID>.p8` |
| `FIREBASE_APP_ID_ANDROID_DEV` | Optional | — | — | No | Enables optional Firebase App Distribution in `cd-dev.yml` |
| `FIREBASE_CREDENTIAL_FILE_CONTENT` | Optional | — | — | No | Firebase service account JSON for App Distribution |

### How to Generate & Base64-Encode Credentials

> Run these locally, paste the output directly into GitHub Secrets, and delete local production key files afterward.

1. **Android Upload Keystore (`.jks`):**
   ```bash
   keytool -genkey -v -keystore upload-keystore.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   base64 -i upload-keystore.jks | tr -d '\n' | pbcopy
   ```
2. **iOS Distribution Certificate (`.p12`) & Provisioning Profile (`.mobileprovision`):**
   - Export your Apple Distribution certificate + private key from **Keychain Access** as `distribution.p12`.
   - Download the matching `.mobileprovision` profile from **developer.apple.com** for each flavor (`com.tugtog.tugtog.dev`, `com.tugtog.tugtog.staging`, `com.tugtog.tugtog`).
   ```bash
   base64 -i distribution.p12 | tr -d '\n' | pbcopy
   base64 -i TugTog_Prod_AppStore.mobileprovision | tr -d '\n' | pbcopy
   ```
3. **App Store Connect API Key (`.p8`):**
   - Create an API Key with **App Manager** role at **App Store Connect → Users and Access → Integrations → App Store Connect API**.
   ```bash
   base64 -i AuthKey_XXXXXXXXXX.p8 | tr -d '\n' | pbcopy
   ```
4. **Google Play Service Account JSON:**
   - In Google Cloud Console, enable **Google Play Android Developer API**, create a Service Account, download the JSON key, and grant it **Release to production / internal testing** permissions in **Google Play Console → Users and permissions**. Paste the raw JSON content into `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`.
5. **Sentry Auth Token:**
   - In **Sentry → Settings → Auth Tokens**, create an internal token with `project:releases` and `org:read` scopes.

---

## 3. Branch Protection & Store Setup Checklist

### GitHub Repository Settings
- [ ] Create branches `develop` and `staging` from `main` (if not yet created).
- [ ] **Branch Protection on `main`:**
  - [ ] Require a pull request before merging (at least 1 approval + CODEOWNERS review from `.github/CODEOWNERS`).
  - [ ] Require status checks to pass before merging: `Secret & Hygiene Scan`, `Format, Analyze & Tests`, `Edge Functions Type Check`, `Android Debug Build (dev)`, `iOS Debug Build (dev)`.
  - [ ] Require branches to be up to date before merging.
  - [ ] Require signed commits and restrict force pushes / deletions.
- [ ] **Branch Protection on `staging` and `develop`:**
  - [ ] Require PR + status checks from `pr-ci.yml`; disable force pushes.
- [ ] **GitHub Environments:**
  - [ ] Create `dev` (no reviewer gate; allow `develop` branch).
  - [ ] Create `staging` (optional reviewer; allow `staging` and `release/*` branches).
  - [ ] Create `production`:
    - [ ] Enable **Required reviewers** (mandatory human approval before any prod job runs).
    - [ ] Set **Deployment branches and tags** to allow only `main` branch and `v*.*.*` tags.

### Google Play Console Setup
- [ ] Register **Staging** app (`com.tugtog.tugtog.staging`) for the **Internal testing** track.
- [ ] Register **Production** app (`com.tugtog.tugtog`).
- [ ] Upload the first signed `.aab` manually once per app (Play API requires an initial manual upload before CI can publish).
- [ ] After a production CI upload (10% staged rollout), monitor Crashlytics/Sentry + Play vitals, then promote `10% → 25% → 50% → 100%` via manual dispatch or Play Console.

### App Store Connect Setup
- [ ] Register App IDs: `com.tugtog.tugtog.dev`, `com.tugtog.tugtog.staging`, `com.tugtog.tugtog`.
- [ ] Create app records for **Staging** (TestFlight Internal) and **Production** (App Store).
- [ ] After `cd-prod.yml` uploads the build, select **Phased Release for Automatic Updates** (7-day gradual rollout: 1% → 2% → 5% → 10% → 20% → 50% → 100%) in App Store Connect before submitting for review.

### Backend-First Production Release Sequence
Always follow [PRODUCTION_DEPLOYMENT.md](../PRODUCTION_DEPLOYMENT.md):
1. Snapshot/verify backups for production Supabase.
2. Push additive database migrations (`make deploy-db`).
3. Deploy Edge Functions (`make deploy-functions`).
4. Bump `version:` in `pubspec.yaml` on `main`, tag `vX.Y.Z`, and push the tag to trigger `cd-prod.yml` (which pauses at the `production` manual approval gate).
