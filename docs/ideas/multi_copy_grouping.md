# Multi-Copy Grouping & Splitting (Pro Feature)

## Problem Statement
**How might we** allow high-volume music sellers to scan multiple copies of the same album efficiently while giving them the flexibility to price and grade them differently if their quality differs?

## Recommended Direction
We will implement a **Hybrid Auto-Group + Manual Split** flow:
- **Auto-Grouping**: When a seller scans a duplicate barcode, the app automatically increments the quantity of the existing draft in the queue *only* if the condition and price defaults match.
- **Manual Splitting**: If a seller has grouped copies but decides one is in a different condition or needs a different price, they can tap a **"Split"** button on the draft card. This decrements the group quantity by 1 and spawns a new single-copy draft card with duplicate details (cloned price/condition/custom image), which they can then edit independently.

---

## Detailed UX Flows

### A. The Scanning Flow (Condition-Aware Grouping)
1. **First Scan**: User scans a barcode. A draft card is created with `quantity: 1`, using the current active defaults (e.g., Condition: **VG+**, Price: **$10**).
2. **Second Scan (Same Defaults)**: User scans the same barcode. The app searches the queue. It finds the card, sees it has the *same barcode* and *same condition/price*. It increments quantity to `quantity: 2`.
3. **Third Scan (Modified Defaults)**: User changes default condition to **Good** and scans the same barcode again. The app searches the queue. It finds the card but sees the condition is different. It creates a **new, separate draft card** with `quantity: 1` (Condition: **Good**).

### B. The Splitting Flow (Manual Override)
1. In the scan queue, the user sees a card for "Thriller" with `Qty: 3 | Condition: VG+ | Price: $15`.
2. They realize one copy has a scratched case and should be cheaper.
3. They tap the **"Split"** icon (exclusive to Pro tier) on the card.
4. **Immediate Update**: 
   - The original card decrements to `Qty: 2`.
   - A new card is inserted immediately above it: `Qty: 1 | Condition: VG+ | Price: $15`.
5. The user taps the condition or price on the new single card to change it to `Condition: Good` and `Price: $8`.

### C. Publishing Flow (Database Sync)
When the user taps **"Publish All"**:
- For cards with `quantity: N`, we map `'quantity': N` in the Supabase batch insert.
- Each unique draft card in the queue becomes a separate listing row in the `listings` table.

---

## MVP Scope & Tier Boundaries

| Feature / UI Element | Free Tier | Pro Tier (Exclusive) |
| :--- | :--- | :--- |
| **Scanning Duplicates** | Always creates separate single-copy draft cards. | Auto-groups duplicate scans (if defaults match). |
| **Quantity Control** | Static (`quantity: 1`). | Displays quantity badge (e.g., `Qty: 3`) on grouped cards. |
| **"Split" Action** | Disabled / Hidden. | Active. Tapping splits 1 copy from a group into a new card. |
| **Group Toggle** | Hidden. | Switch tile in Defaults Panel: "Group Identical Barcodes". |

---

## Not Doing (and Why)
*   **Nested Sub-Copy Grid (Variation B)**: We will not build a nested list of copy rows inside a single card. This would require rewriting `QueueItemCard` layout extensively and adding complex state management. Splitting into separate draft cards keeps the existing card design and editing sheets completely intact.
*   **Bulk Splitting**: We won't allow splitting a group of 5 into (3 and 2) in one click. Splitting will always peel off exactly 1 copy at a time. If they want to split off 2 copies, they tap "Split" twice. This keeps the UX clean and button interactions simple.
