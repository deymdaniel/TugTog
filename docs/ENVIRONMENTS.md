# TugTog Multi-Environment Setup

TugTog uses three isolated **Flutter flavors** (`dev`, `staging`, `prod`) so all three builds can be installed side-by-side on the same physical Android or iOS device without overwriting data or confusing environments.

## Flavor Matrix

| Flavor | Entry Point | Android `applicationId` / iOS Bundle ID | Display Name | Deep Link Scheme | Banner |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `dev` | `lib/main_dev.dart` | `com.tugtog.tugtog.dev` | `TugTog Dev` | `tugtog-dev://` | `DEV` (teal) |
| `staging` | `lib/main_staging.dart` | `com.tugtog.tugtog.staging` | `TugTog Staging` | `tugtog-staging://` | `STAGING` (amber) |
| `prod` | `lib/main_prod.dart` | `com.tugtog.tugtog` | `TugTog` | `tugtog://` | None |

## Local Development Setup

1. Copy the client configuration template (gitignored after copy):
   ```bash
   cp config/env.example.json config/dev.json
   ```
2. Fill in `SUPABASE_ANON_KEY` (and optional RevenueCat / Sentry keys) in `config/dev.json`.
   - `config/*.json` is **never** bundled under `assets:` in `pubspec.yaml` and is injected strictly at compile time via `--dart-define-from-file`.
   - Only `config/env.example.json` is committed.
3. For local Supabase Edge Functions, copy the server-only template:
   ```bash
   cp supabase/.env.example supabase/.env
   ```
   Never place server secrets (`XENDIT_SECRET_KEY`, `XENDIT_WEBHOOK_TOKEN`, `DISCOGS_TOKEN`, `GOOGLE_VISION_API_KEY`, or Supabase service role keys) in `config/*.json`.
4. Start the app with `make`:
   - Full local stack: `make dev`
   - iOS device/simulator: `make dev-ios`
   - Android device/emulator: `make dev-android`
   - Staging on device (requires `config/staging.json`): `make run-staging-ios` / `make run-staging-android`

## Fail-Fast Startup Validation

`EnvConfig` (`lib/core/config/env_config.dart`) is the only file in `lib/` that calls `String.fromEnvironment`. On startup:
- Rejects any `APP_ENV` mismatch against the flavor entry point (`main_dev.dart`, `main_staging.dart`, `main_prod.dart`).
- Rejects missing or placeholder `SUPABASE_ANON_KEY`.
- Enforces `https://` and forbids `localhost`, `127.0.0.1`, `10.0.2.2`, and `::1` for `staging` and `prod`.
- Validates `SENTRY_DSN` uses `https://` when provided.

## Backend Isolation Checklist

| Service | `dev` | `staging` | `prod` |
| :--- | :--- | :--- | :--- |
| **Supabase** | Local Docker (`http://127.0.0.1:54321`) | Dedicated staging cloud project | Dedicated prod cloud project |
| **Edge Function `APP_DEEP_LINK_SCHEME`** | `tugtog-dev` | `tugtog-staging` | `tugtog` |
| **Xendit** | Mock / Test keys | Test keys | Live keys (CI/Supabase secrets only) |
| **RevenueCat** | Sandbox / mock mode | Separate staging app keys | Production app keys |
| **Sentry** | Optional (`environment: dev`) | Separate DSN or `environment: staging` | Prod DSN (`environment: prod`) |

### Future Firebase / Push Notification Config Paths

When Firebase or APNs configs are added, isolate them per flavor:
- Android: `android/app/src/{dev,staging,prod}/google-services.json`
- iOS: `ios/Runner/Firebase/{dev,staging,prod}/GoogleService-Info.plist` (copied by an Xcode Run Script phase keyed on `${CONFIGURATION}`)

## Security Boundary Rules

- **Never** keep `config/prod.json` or production signing keys on developer machines. Production builds run exclusively in protected GitHub Actions jobs (Phase 6).
- **Never** restore raw production database dumps into `staging` without automated PII anonymization.
