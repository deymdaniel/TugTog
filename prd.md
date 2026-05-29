# Product Requirements Document (PRD)
## Project Name: Second-Hand CD & Vinyl Marketplace (PH/SEA)

### 1. Executive Summary
A localized, cross-platform mobile marketplace dedicated to second-hand physical music media (CDs and Vinyl) in the Philippines and Southeast Asia. The platform eliminates the chaos of scattered Facebook groups and generic platforms by providing automated, high-velocity listing tools for sellers, automated local shipping structures, and an airtight, video-enforced escrow system to protect against scams.

### 2. Target Audience
* **Buyers:** Music collectors and audiophiles searching for specific pressings without navigating disorganized social media threads.
* **Casual Sellers:** Individuals decluttering personal collections.
* **Pro/Bulk Sellers:** Independent physical record stores (e.g., Cubao X, Makati Cinema Square) and bulk importers requiring high-velocity inventory management and seamless online/offline inventory synchronization.

### 3. Core Features & User Flows

#### 3.1. Velocity Listing & Quality Grading Systems
* **On-Device Barcode Scanning (Free Tier):** Leverages Google ML Kit (`mobile_scanner`) to extract barcodes entirely on-device at no infrastructure cost. Matches barcodes against the internal metadata cache first, falling back to the Discogs API to auto-populate title, artist, release year, genre, and cover art.
* **Global Metadata Caching:** Implements a shared database cache (`cached_releases`) that saves metadata whenever a unique CD is scanned. Subsequent scans of the same barcode pull data locally from Supabase, eliminating reliance on the Discogs API and mitigating external rate limits.
* **Rapid-Scan Background Queue & Batch Publisher:** To respect Discogs’ strict 60 requests/minute rate limit, cold-lookup items are queued locally. Users can scan multiple items in rapid succession, manually edit prices and conditions offline, and then execute a single "List All" batch upload to the database.
* **Unified Condition Grading & 2-Way Review Metric:** A standard, forced-choice tap grid based on the Goldmine Standard (Mint, VG+, Good). Sellers must explicitly tag items as "Play-Tested" or "Visual Grade Only". Buyers provide an explicit "Grading Accuracy" score during reviews to enforce grading integrity.

#### 3.2. Secure Escrow & Automated Dispute Engine
* **Payment Gateway Split:** Powered by PayMongo for marketplace payments, natively integrating QR Ph (GCash, Maya, local banking apps) and card payments. Funds are frozen in the platform's merchant account upon checkout.
* **Automated Delivery Webhooks:** Integrates with logistics webhooks to precisely trace delivery completion. Delivery confirmation immediately initiates a strict 48-hour review window.
* **Anti-Fraud Unboxing Continuity Rule:** To eliminate "rip-and-return" scams (where a buyer copies lossless audio and fabricates an issue), buyers reporting performance defects must upload an unedited, single-take video proof. The video must show the courier's uncut bubble mailer package revealing the matching shipping label, the opening of the package, the disc being inserted into the player, and the playback skip error. Static photos are rejected for performance defects.
* **Partial Refund Architecture:** To save bulk sellers from paying return shipping on a single defective disc within a massive batch order, the app UI allows the seller to negotiate and dispatch a partial refund through the PayMongo escrow split before the funds clear.

#### 3.3. Homepage Architecture & Retention Strategy
* **Zero Recommendation Algorithms (MVP):** Explicitly states that NO machine-learning recommendation algorithm will be built for the MVP to avoid the "cold start" problem.
* **Query-Driven Feeds:** The mobile landing homepage relies on simple, high-performance query-driven feeds:
    * *Just Dropped:* Horizontal scrolling feed showing listings sorted in reverse chronological order for immediate FOMO tracking.
    * *Staff Picks:* Horizontal scrolling feed showing high-value/highly-sought items flagged by the platform admin (`is_staff_pick = true`).
    * *Browse by Genre (Discovery Engine):* A grid category list showcasing core genre tags fetched from Discogs API to direct user discovery. Clicking a genre triggers a hybrid search spanning official tags and user notes, catching micro-genres perfectly.
    * *Deep Search Engine:* Search text is heavily sanitized (punctuation removed) and matched against title, artist, genre arrays, and seller notes simultaneously.

#### 3.4. "Like / Favorite" Engagement Loop
* **Engagement & Save Utility:** Buyers can favorite/like any active listing to save it for future checkout consideration.
* **Favorites Schema & Data Base:** Supported by a backend `favorites` table (`id`, `user_id`, `listing_id`).
* **Future Recommendation Baseline:** Liking behaviors capture a clean user-preference dataset to train recommendation engines in later development phases.

#### 3.5. Standalone Admin Web Dashboard (Option B)
* **Dedicated Admin Interface:** The platform utilizes a separate web-based Admin Dashboard application connecting directly to the central Supabase backend. There is NO administrative interface or native POS check-out register inside the mobile client.
* **Administrative Scope:** The dashboard empowers system operators to handle:
    * *Staff Pick Curation:* Toggle the `is_staff_pick` boolean flag on the `listings` table.
    * *Dispute Arbitration:* Review and arbitrate uploaded single-take unboxing continuity videos to resolve disputes.
    * *Platform Management:* Manage user profiles, monitor multi-channel bulk store sync status, and view platform metrics and transaction analytics.

#### 3.6. Pro Seller Tier & Bulk Inventory Sync Dashboard
* **Multi-Channel Inventory Sync:** Unlocks specialized inventory management capabilities for physical brick-and-mortar retail stores. 
* **Real-time De-listing:** When a bulk seller marks an item as sold physically in their store via their catalog management dashboard, a database deletion instantly syncs to the mobile marketplace app, permanently preventing "ghost stock" double-selling.


### 4. Logistics & Shipping Architecture
* **Intra-Manila (On-Demand):** Integrated via Lalamove API for real-time distance-based pricing. Alternatively supports "Buyer Pays Courier Cash-on-Delivery" to remove delivery accounting completely from the platform's escrow system.
* **Nationwide & SEA Expansion (Standard Courier):** Handled via a localized J&T Express Shipping Matrix configured in Supabase, paving the way for regional SEA coverage. Shipping costs are computed entirely by the app during checkout based on an automated weight matrix (e.g., 1–4 CDs mapped to the <500g bracket) combined with a regional distance lookup table. Sellers have no ability to manually override or inflate shipping quotes.

### 5. Monetization Strategy
* **Marketplace Commission:** A fixed 3% to 5% processing fee deducted automatically from completed escrow transactions.
* **Pro Subscription Tier:** A flat monthly/annual SaaS fee to unlock multi-channel bulk inventory management synchronization and advanced seller analytics.
* **Compliance Split:** To conform to App Store guidelines, marketplace transactions for physical goods are processed directly via PayMongo (QR Ph/Cards), while digital Pro subscriptions are routed through native In-App Purchases (via RevenueCat) to avoid app rejection.

### 6. Cold Start & Launch Roadmap
* **Phase 1 (Concierge Supply Seeding):** Physically visit targeted anchor brick-and-mortar record shops. Pre-populate their digital stores by manually scanning their backstock using the app's rapid scanning tools in exchange for lifetime premium access.
* **Phase 2 (FB Group Migration):** Directly pitch high-volume sellers in local collector groups by presenting the time-saving properties of the Barcode Rapid-Scan Queue.
* **Phase 3 (Database Pre-Caching & Wishlists):** Use the Discogs API to populate a searchable, rich music database before listings go live. Users can "Wishlist" unavailable items, creating a concentrated demand pool that auto-notifies buyers the second a copy is scanned into the system.
* **Phase 4 (The Scheduled Drop):** Leverage anchor sellers to advertise coordinated, exclusive inventory "drops" on the platform to drive immediate user acquisition and high-velocity marketplace testing.

### 7. API Compliance & Attribution Requirements
* **Discogs Data Attribution:** Must display "Data provided by Discogs" with a hyperlink to discogs.com adjacent to data pulled from the API (implemented on listing details).
* **Settings Page Notice (Pending):** Once the Settings/About page is created, it MUST include the exact string: *"This application uses Discogs' API but is not affiliated with, sponsored or endorsed by Discogs. 'Discogs' is a trademark of Zink Media, LLC."*
