# High-Velocity Bulk Listing Flow Design

## 1. Context & Goal
Bulk sellers on TugTog who list hundreds of CDs at a time find the current listing process inefficient. Specifically, manually inputting the condition, price, and notes for every single item *after* batch scanning creates a massive bottleneck. The goal of this design is to drastically reduce the time to list 100+ items by introducing batch operations and inline editing, accommodating both sellers who price items uniformly and those who vary pricing per item.

## 2. Architecture & Components

The bulk listing flow will be enhanced through three primary components:

### A. Pre-Scan Default Templates
- **Component:** `ScanDefaultsConfigurator` (Bottom Sheet / Dialog) on the `scan_listing_screen`.
- **Functionality:** Before scanning barcodes, sellers can tap a "Configure Defaults" button. They can set a baseline `price`, `condition` (e.g., VG+), `grading` standard (Visual vs Play-Tested), and generic `notes`. 
- **Data Flow:** These defaults are stored in the active scanning session state (or a lightweight Hive/SharedPreferences key). Every successful barcode scan that resolves from Discogs will automatically merge with these default values when added to the local queue.

### B. High-Density Quick-Edit Grid
- **Component:** A revamped `queue_list_view` on the scanner screen.
- **Functionality:** Transition from a standard list tile that requires tapping into a new screen to a spreadsheet-like card. 
  - **Inline Editing:** The `price` and `condition` fields are exposed directly on the queue item card. Tapping them opens a quick numeric keyboard (for price) or a quick-select modal (for condition) instead of navigating away.
  - **Media:** The Discogs default image is shown. A quick action button allows taking custom photos directly from the queue without navigating to the full form.

### C. Batch Apply Actions
- **Component:** A multi-select state management system for the queue.
- **Functionality:** 
  - Sellers can long-press or tap a "Select" mode to pick multiple items in their scan queue.
  - A contextual bottom action bar appears (e.g., `BatchActionBar`) with options: "Set Price", "Set Condition", "Delete".
  - **Data Flow:** Applying a batch action updates the respective fields for all selected items in the Hive local queue simultaneously, triggering a single UI rebuild.

## 3. Data Flow & State Management
- **Local Persistence:** The existing Hive local queue will be updated to store `price`, `condition`, `notes`, and `custom_images` along with the core Discogs metadata.
- **Upload Pipeline:** When the seller taps "List All", the app will iterate through the queue. It will first upload any custom images to Supabase Storage, retrieve the URLs, and then batch insert the final `listings` rows into Supabase.

## 4. Edge Cases & Error Handling
- **Missing Prices/Conditions:** If a seller forgets to set defaults and doesn't batch apply, validation must catch items with missing required fields (price/condition) when they tap "List All", highlighting the incomplete items in the grid.
- **Image Upload Failures:** If a custom image fails to upload during the bulk "List All" operation, the specific item should fail gracefully and remain in the queue, while successful items are published and removed.

## 5. Verification Plan
- Verify that setting defaults correctly applies to newly scanned items, but not previously scanned items.
- Verify that batch applying a price of "300" updates all selected items in the UI and in the Hive local storage immediately.
- Verify that inline editing a single item does not affect the rest of the queue.
