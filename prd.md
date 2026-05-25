# Product Requirements Document (PRD)
## Project Name: Second-Hand CD & Vinyl Marketplace (PH/SEA)

### 1. Executive Summary
A localized, cross-platform mobile marketplace dedicated to second-hand physical music media (CDs and Vinyl) in the Philippines and Southeast Asia. The platform addresses the scattered landscape of social media groups and generic marketplaces by introducing rapid batch-listing tools for sellers and a strict, video-enforced escrow system for buyers to eliminate scams. 

### 2. Target Audience
* **Buyers:** Audiophiles and collectors looking for specific pressings without wading through poorly formatted social media listings.
* **Casual Sellers:** Users offloading small personal collections.
* **Bulk/Pro Sellers:** Independent physical record shop owners (e.g., Cubao X, Makati Cinema Square) and bulk importers who need efficient inventory management.

### 3. Core Features & User Flows

#### 3.1. Rapid Scan Batch Posting (Solving Seller Friction)
* **On-Device Barcode Scanning:** Utilizes Google ML Kit (`mobile_scanner` in Flutter) for instant, zero-cost barcode recognition.
* **Metadata Auto-Fill (Discogs API):** Automatically fetches album title, artist, year, genre, and cover art using the Discogs API.
* **Background Queue System:** Caches scanned barcodes locally and processes API calls sequentially to respect the Discogs 60 requests/min rate limit.
* **Quick Grading UI:** A forced-choice tap grid based on the Goldmine Standard (Mint, VG+, Good).
* **Listing Tags:** Mandatory tagging of items as either "Play-Tested" or "Visual Grade Only" to manage buyer expectations.

#### 3.2. Secure Escrow & Strict Dispute Resolution
* **Payment Gateway:** Integrated with PayMongo for GCash, Maya, QR Ph, and card payments. Funds are held in escrow.
* **48-Hour Dispute Window:** Triggered by courier delivery confirmation webhooks (e.g., Lalamove, J&T).
* **Mandatory Video Proof:** To combat "rip-and-return" scams, buyers reporting a skipping disc must upload an unedited video of the CD playing in a stereo system. Photos are explicitly rejected for audio issues.
* **Partial Refund Mechanism:** Sellers can offer partial refunds on batch orders (e.g., refunding 1 disc out of a 50-CD order) directly through the app UI, avoiding full-batch return shipping costs.

#### 3.3. Pro Seller Subscription Tier (Monetization & B2B)
* **Built-in POS System:** A tablet-optimized interface within the mobile app acting as a Point of Sale for physical stores.
* **Inventory Sync:** Ringing up a CD in the physical store instantly delists it from the mobile marketplace to prevent "ghost stock" and double-selling.

### 4. Technical Architecture
* **Frontend:** Flutter (iOS & Android).
* **Backend & Database:** Supabase (PostgreSQL). Chosen for ACID compliance required in financial escrow states and relational data modeling for marketplace entities.
* **Storage:** Supabase Storage (heavily optimized/compressed on the client side to manage the shared 1GB free tier limit).

### 5. Future Considerations
* **Spine OCR:** Integrating Google Cloud Vision API to extract text from stacks of CDs that lack barcodes.
