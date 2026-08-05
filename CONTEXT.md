# TugTog Domain Glossary & Architecture Seams

This document defines the ubiquitous language and domain model concepts across TugTog's Flutter client, database RPCs, and Edge Functions.

---

## Domain Concepts & Seams

### Scan Subsystem
* **ScanQueueEngine**: A deep stateful module (`lib/services/scan_queue_engine.dart`) that manages scanning queue state, barcode debouncing, multi-copy grouping/splitting, batch mutations, and draft session auto-persistence behind a minimal interface.
* **ScanQueueItem**: Strongly-typed immutable domain entity (`lib/models/scan_queue_item.dart`) representing a scanned record or CD entry in the listing queue with price, condition grade, testing tags, copy quantity, custom photo paths, and release metadata.
* **ScanDraftsService**: Disk persistence adapter (`lib/services/scan_drafts_service.dart`) utilizing Hive to store active scanner sessions and named user drafts.

### Metadata Subsystem
* **ReleaseMetadataResolver**: Metadata lookup engine (`lib/services/metadata_engine_service.dart`) managing Discogs rate-limiting, authenticated image proxy streams, CD vs Vinyl format auto-detection, and local Supabase `musicbrainz_cache` fallbacks.

### Marketplace Catalog Subsystem
* **MarketplaceCatalog**: Query and feed module consolidating Supabase `get_personalized_feed` RPCs, memory caching (`FeedCacheService`), saved search matching, and catalog pagination.

### Order & Escrow Subsystem
* **EscrowOrderEngine**: Financial lifecycle engine handling checkout payment sessions (Xendit), courier dispatching (Lalamove), dispute video verification, and Realtime status subscriptions.
