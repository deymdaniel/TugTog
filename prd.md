# Product Requirements Document (PRD)
## Project Name: Second-Hand CD & Vinyl Marketplace (PH/SEA)

### 1. Executive Summary
A localized, cross-platform mobile marketplace dedicated to second-hand physical music media (CDs and Vinyl) in the Philippines and Southeast Asia. The platform eliminates the chaos of scattered Facebook groups and generic platforms by providing automated, high-velocity listing tools for sellers, seamless local logistics automation, and an airtight, video-enforced escrow system to protect against scams.

### 2. Target Audience
* **Buyers:** Music collectors and audiophiles searching for specific pressings without navigating disorganized social media threads.
* **Casual Sellers:** Individuals decluttering personal collections.
* **Pro/Bulk Sellers:** Independent physical record stores (e.g., Cubao X, Makati Cinema Square) and bulk importers requiring robust inventory management and multi-channel synchronization.

### 3. Core Features & User Flows

#### 3.1. Velocity Listing Systems
* **On-Device Barcode Scanning (Free Tier):** Leverages Google ML Kit (`mobile_scanner`) to extract barcodes entirely on-device at no infrastructure cost. Matches barcodes against the Discogs API to auto-populate title, artist, release year, genre, and cover art.
* **AI Spine OCR Scanning (Premium Tier):** Utilizes Google Cloud Vision API to read titles from a stacked photo of 10–15 CD spines simultaneously. 
    * *Free Allowance:* Non-paying users receive exactly 3 free spine scans per calendar month to sample the utility. 
    * *Pro Lock:* Exceeding 3 scans prompts an up-sell wall to the Pro Seller Tier.
* **Rapid-Scan Background Queue:** To respect Discogs’ strict 60 requests/minute rate limit, scanned items are queued locally (via Hive/SQLite) and processed sequentially in the background at a safe interval (1 request per 1.5 seconds).
* **Unified Condition Grading:** A standard, forced-choice tap grid based on the Goldmine Standard (Mint, VG+, Good). Sellers must explicitly tag items as "Play-Tested" or "Visual Grade Only".

#### 3.2. Secure Escrow & Automated Dispute Engine
* **Payment Gateway Split:** Powered by PayMongo for marketplace payments (GCash, Maya, QR Ph, Card). Funds are frozen in the platform's merchant account upon checkout.
* **Automated Delivery Webhooks:** Integrates with logistics webhooks to precisely trace delivery completion. Delivery confirmation immediately initiates a strict 48-hour review window.
* **Anti-Fraud Dispute Logic:** To eliminate "rip-and-return" scams (where a buyer copies lossless audio and fabricates an issue), buyers reporting skipping or physical defects must upload an unedited, clear video proof playing the defective disc in a stereo player. Static photos are rejected for performance defects.
* **Partial Refund Architecture:** To save bulk sellers from paying return shipping on a single defective disc within a massive batch order, the app UI allows the seller to negotiate and dispatch a partial refund through the PayMongo escrow split before the funds clear.

#### 3.3. Pro Seller Tier & POS Integration
* **Hybrid Business Management System:** Unlocks a tablet-optimized layout transforming the app into an in-store Point of Sale (POS) system for physical shops.
* **Real-time Inventory Sync:** Ringing up an item at a physical checkout instantly issues a database deletion to the mobile marketplace app, permanently preventing "ghost stock" double-selling.

### 4. Logistics & Shipping Architecture
* **Intra-Manila (On-Demand):** Integrated via Lalamove API for real-time distance-based pricing. Alternatively supports "Buyer Pays Courier Cash-on-Delivery" to remove delivery accounting completely from the escrow system.
* **Nationwide (Standard Courier):** Handled via a local J&T Express Shipping Matrix configured in Supabase. Shipping costs are computed entirely by the app during checkout based on an automated weight matrix (e.g., 1–4 CDs mapped to the <500g bracket) combined with a regional distance lookup table. Sellers have no ability to manually override or inflate shipping quotes.

### 5. Monetization Strategy
* **Marketplace Commission:** A fixed 3% to 5% processing fee deducted automatically from completed escrow transactions.
* **Pro Subscription Tier:** A flat monthly/annual SaaS fee to unlock unlimited Spine OCR scanning, multi-channel POS inventory sync, and advanced seller analytics.
* **Compliance Split:** To conform to App Store guidelines, marketplace transactions for physical goods are processed directly via PayMongo, while digital Pro subscriptions are routed through native In-App Purchases (via RevenueCat) to avoid app rejection.

### 6. Cold Start & Launch Roadmap
* **Phase 1 (Concierge Supply Seeding):** Physically visit targeted anchor brick-and-mortar record shops. Pre-populate their digital stores by manually scanning their backstock using the app's rapid scanning tools in exchange for lifetime premium access.
* **Phase 2 (FB Group Migration):** Directly pitch high-volume sellers in local collector groups by presenting the time-saving properties of the Spine OCR scanner.
* **Phase 3 (Discogs Catalog Pre-Caching & Wishlists):** Use the Discogs API to populate a searchable, rich music database before listings go live. Users can "Wishlist" unavailable items, creating a concentrated demand pool that auto-notifies buyers the second a copy is scanned into the system.
* **Phase 4 (The Scheduled Drop):** Leverage anchor sellers to advertise coordinated, exclusive inventory "drops" on the platform to drive immediate user acquisition and high-velocity marketplace testing.
