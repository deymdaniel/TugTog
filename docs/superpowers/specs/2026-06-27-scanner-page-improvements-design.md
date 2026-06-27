# Scanner Page Layout & Quantity Count Improvements

## 1. Overview
This design document describes improvements to the TugTog Scanner Page to address visual layout issues with duplicate listings and ensure accurate quantity tracking in the listing queue.

## 2. Problem Statement
1.  **UX Layout Issue:** When duplicate scans are auto-grouped, the "Split" button is added to the metadata `Wrap`. Because of horizontal space limitations, this causes the metadata to wrap into two rows, creating an uneven and cluttered card layout.
2.  **Grading Method Redundancy:** The grading method label ("Visual" / "Tested") takes up additional horizontal space on the scanned item card, contributing to visual clutter.
3.  **Inaccurate Quantity Counts:** The scanned queue headers and the main "List N Items" button display the count of unique card records in the queue instead of the sum of physical items (including duplicate quantities stacked under a single card).

## 3. Proposed Changes

### 3.1. Relocate Split Button & Remove Grading Label
In `lib/widgets/queue_item_card.dart`:
*   **Remove Grading Label:** Delete the `compactMethod` text display from the metadata Wrap. The metadata Wrap will now exclusively render `[Media Type] [Price Chip] [Condition Chip]`.
*   **Reposition Split Action:** Move the Split button to the far right side of the card, directly adjacent to the chevron. This separates queue structural actions from item metadata and prevents any multi-line wrapping.

### 3.2. Update Quantity Calculations in Queue
In `lib/screens/scan_listing_screen.dart`:
*   **Total Quantity Getter:** Replace `totalItems` with a `totalQuantity` getter that computes the sum of the `quantity` fields for both queued and manual items.
*   **Scanned Queue Header:** Compute `totalQueuedQuantity` (sum of quantities of all items in `_queuedItems`) and display it in the section header: `${totalQueuedQuantity} items`.
*   **Manually Added Queue Header:** Compute `totalManualQuantity` (sum of quantities of all items in `_manualItems`) and display it in the section header: `${totalManualQuantity} items`.
*   **List Button Label:** Bind the main button label to `totalQuantity` so it reads: `List $totalQuantity Items`.

## 4. Verification Plan

### Manual Verification
1.  **Layout Verification:**
    *   Scan duplicates to trigger auto-grouping (e.g. quantity = 2).
    *   Verify the Split button appears on the far right and the metadata does not wrap.
    *   Verify the "Visual" / "Tested" text is no longer shown on the card.
    *   Tap the right-aligned Split button and verify the card splits into two separate cards of quantity 1.
2.  **Quantity Verification:**
    *   With multiple quantities of a CD stacked in the queue (e.g. 2 copies of CD A, 1 copy of CD B), verify the header reads "3 items".
    *   Verify the bottom publish button reads "List 3 Items".
    *   Verify that clicking publish successfully inserts 3 listings to the database.
