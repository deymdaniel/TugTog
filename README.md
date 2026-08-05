# TugTog

TugTog is a peer-to-peer mobile marketplace for physical media (vinyl records, CDs, cassettes) built with Flutter and Supabase. It includes automated barcode metadata scanning, structured in-app offer negotiations, Xendit escrow payment processing, Lalamove courier delivery dispatch, and client-side unboxing video compression for disputes.

## Tech stack

* **Client:** Flutter (Dart), Hive (local queue persistence), Mobile Scanner (ML Kit)
* **Backend & database:** Supabase (PostgreSQL 17, Realtime, Auth, Storage, Edge Functions in TypeScript/Deno)
* **Payments & escrow:** Xendit API via Supabase Edge Functions
* **Delivery & fulfillment:** Lalamove API via Supabase Edge Functions
* **Subscriptions:** RevenueCat SDK for mobile IAP sync
* **External APIs:** Discogs API (proxy isolate and edge function) and MusicBrainz API

## Architecture overview

```
┌─────────────────────────────────────────────────────────┐
│                   Flutter Mobile App                    │
└───────────┬─────────────────┬─────────────────┬─────────┘
            │                 │                 │
            ▼                 ▼                 ▼
     Supabase Auth       PostgreSQL 17      Local Storage
      & Realtime       (RLS & ACID RPCs)   (Hive Drafts)
            │                 │
            └─────────┬───────┘
                      ▼
            Deno Edge Functions
   ┌──────────────────┼──────────────────┐
   ▼                  ▼                  ▼
Xendit API       Lalamove API       Discogs API
(Escrow Invoices) (Delivery Quote) (Metadata Proxy)
```

## Key features

### Barcode scanning and metadata lookup
* Scans album barcodes using ML Kit camera integration.
* Validates UPC/EAN checksums (Modulo 10 check digit) to discard partial reads.
* Queries Discogs and MusicBrainz APIs through a rate-limited background isolate (1 lookup per 1.5 seconds) and a server-side image proxy to satisfy third-party API rate limits.

### Structured negotiation and chat
* Real-time buyer-seller messaging using Supabase Realtime.
* In-chat offer and counter-offer flow with a maximum limit of 3 active offers per buyer per listing.
* Anti-leakage regex validation preventing buyers and sellers from exchanging phone numbers, external payment handles, or off-platform URLs.

### Escrow checkout and payment settlement
* Checkout session initialization via Xendit invoice API.
* Multi-phase order state machine: `pending_payment` -> `paid_escrow` -> `shipped` -> `delivered` -> `completed` (or `dispute_opened`).
* Automated release of escrow funds to sellers upon buyer confirmation or terminal window expiry using ACID PostgreSQL functions.

### Automated courier delivery
* On-demand shipping quote generation via Lalamove API.
* Automated pickup dispatch when an order enters the shipping phase.
* Real-time driver tracking and status webhook sync.

### Dispute resolution and storage pruning
* Client-side unboxing video compression (max 15 seconds at 480p, ~3MB) before uploading to private Supabase storage.
* Automated 7-day post-resolution storage cleanup via PostgreSQL cron and serverless edge functions.

## Local development

### Prerequisites
* Flutter SDK (3.x+)
* Docker Desktop (required for local Supabase CLI)
* Supabase CLI
* Make CLI utility

### Setup steps

1. Clone the repository:
   ```bash
   git clone https://github.com/deymdaniel/TugTog.git
   cd TugTog
   ```

2. Create local environment files `.env` and `supabase/.env` based on `.env.example`:
   ```bash
   cp .env.example .env
   cp .env.example supabase/.env
   ```

3. Start the local Supabase containers and Flutter development environment:
   ```bash
   make dev
   ```

4. Reset the local database schema and seed test data when needed:
   ```bash
   make reset-db
   ```

## Development commands

The project uses a `Makefile` to simplify development tasks:

| Command | Description |
| :--- | :--- |
| `make dev` | Starts local Supabase containers and launches the Flutter application. |
| `make reset-db` | Resets local Postgres database and applies migrations and seed data. |
| `make test-lifecycle` | Runs end-to-end checkout and delivery lifecycle test scripts against the local database. |
| `make test-payments-live` | Simulates Xendit payment webhook callbacks locally via ngrok. |
| `make test-delivery-live` | Simulates Lalamove delivery status webhooks locally. |

## Verification and testing

Run the Flutter unit and widget test suite:
```bash
flutter test
```

Run static code analysis:
```bash
flutter analyze
```
