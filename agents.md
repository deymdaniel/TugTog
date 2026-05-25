# AI Agent Development Instructions (AGENTS.md)

## 1. Project Context
You are assisting in the development of a cross-platform mobile application built with Flutter and Supabase. The application is a specialized second-hand marketplace for physical music media (CDs/Vinyl) featuring an escrow payment system, background API queueing, and a specialized Point of Sale (POS) interface.

## 2. Tech Stack & Dependencies
* **Frontend:** Flutter (Dart)
* **Backend:** Supabase (PostgreSQL, Auth, Storage, Edge Functions)
* **Payments:** PayMongo API
* **Metadata Provider:** Discogs API
* **Key Flutter Packages:** `mobile_scanner` (ML Kit), `http`, `shared_preferences` / `hive` (for local queueing), `image_picker`, `video_compress`.

## 3. Supabase Database Standards (CRITICAL)
* **Relational Design:** Use strict PostgreSQL relational modeling. Avoid NoSQL-style data duplication. Entities like `Users`, `Listings`, `Orders`, and `Escrow_Transactions` must be properly foreign-keyed.
* **Declarative Schemas:** Maintain a single source of truth for the database schema in SQL files. All migrations must be written declaratively.
* **Row-Level Security (RLS):** RLS MUST be enabled on every table. 
    * Write explicit policies for `SELECT`, `INSERT`, `UPDATE`, and `DELETE`.
    * Example: Only the `buyer_id`, `seller_id`, and `admin` can view the mandatory dispute video proof in the `Disputes` table.
* **ACID Compliance:** Rely on PostgreSQL's ACID properties for the escrow flow. Ensure state changes (e.g., moving funds from held to disbursed) are handled in single transactions to prevent race conditions.
* **Resource Management:** The project shares a free tier organization (500MB DB, 1GB Storage). Optimize data types and ensure soft-deletes don't bloat the database unnecessarily.

## 4. Flutter Development Standards
* **Discogs API Handling:** * ALWAYS include the required headers: `Authorization: Discogs token=<token>` and a custom `User-Agent`.
    * Implement a local queue (e.g., using Hive or SQLite) for the "Rapid Scan" feature. Process barcode lookups in a background isolate/worker at a maximum rate of 1 request per 1.5 seconds to avoid hitting the 60 req/min limit.
    * Cover art image URLs from Discogs MUST be fetched using the authenticated headers in the Flutter `Image.network` widget.
* **Media Optimization:** Aggressively compress images and limit dispute video uploads to 15 seconds at 480p resolution BEFORE uploading to Supabase Storage to conserve the 1GB limit.
* **Cross-Platform UI:** Ensure UI is responsive. The Pro Seller POS view should dynamically adapt to a tablet layout (split pane) compared to the standard mobile phone view.
* **State Management:** [Insert preferred state management here, e.g., Riverpod or Bloc]. Ensure separation of concerns between UI, Business Logic, and Data/API layers.

## 5. Security & API Key Management
* Never hardcode the Discogs Personal Access Token or PayMongo Secret Keys in the Dart code.
* Use `.env` files for local development and securely inject environment variables during the CI/CD build process.
* Use Supabase Edge Functions for all sensitive PayMongo API interactions (e.g., creating payment intents, processing webhooks) so the client never handles actual money flows directly.
