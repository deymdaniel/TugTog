# Implementation Plan: Phase 2 - In-Chat Offer Engine & Expiry Limits

This plan outlines the database, service, and frontend modifications required to build the in-chat negotiation offer engine with a strict 24-hour checkout expiration for accepted offers.

## Core Rules & Anti-Spam Design

1. **First to Pay Wins**: 
   * Accepting an offer does *not* lock the inventory. The listing remains active and purchasable at full price by other users.
   * If another buyer checks out first, the active offer is automatically invalidated (marked as `'expired'`).
   * **Webhook Safety**: If two payments are initiated concurrently and both complete, the first webhook marks the item as sold. The second webhook detects that `is_sold` is already `true` and automatically triggers a transaction refund via the PayMongo API, preventing double-selling.
2. **Offer Rate Limit (3-Offer Cap)**:
   * A buyer can make a maximum of **3 offers** per listing/room.
   * Enforced at the database trigger level when inserting new offer messages.
3. **Price Floor (Anti-Lowballing)**:
   * Offers must be **at least 70%** of the current listing price.
4. **Offer Expirations**:
   * **Pending Offers**: Expire automatically after **48 hours** if ignored.
   * **Accepted Offers**: Expire automatically after **24 hours** if the buyer fails to checkout.

---

## Proposed Changes

### Central Database (Supabase)

---

#### [NEW] [20260604161000_add_chat_offers.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260604161000_add_chat_offers.sql)
Create the database migration to add offer columns, triggers, and state machine validation.

* Add columns to `public.messages`:
  * `offer_amount_cents` (INT, NULL) - must be > 0.
  * `offer_status` (TEXT, NULL) - checked against `('pending', 'accepted', 'declined', 'expired', 'retracted')`.
  * `offer_expires_at` (TIMESTAMPTZ, NULL).

* Create `BEFORE INSERT` trigger function `public.check_message_offer_rules()`:
  * Verifies sender is the buyer of the chat room.
  * Asserts the offer amount is at least 70% of the listing's current price.
  * Asserts the buyer has not exceeded the 3-offer limit for this room.
  * Sets the new offer's status to `'pending'` and `offer_expires_at = now() + interval '48 hours'`.
  * Automatically marks any previous `'pending'` offers in that room as `'expired'`.

* Update `BEFORE UPDATE` trigger function `public.check_message_restricted_fields()`:
  * Allows updating `is_read`, `offer_status`, and `offer_expires_at`.
  * Verifies only the seller can update `offer_status` to `'accepted'` or `'declined'`.
  * Verifies only the buyer can update `offer_status` to `'retracted'` (and only if currently `'pending'`).
  * Auto-sets `offer_expires_at = now() + interval '24 hours'` when status changes to `'accepted'`.
  * Enforces state machine immutability once status shifts out of `'pending'`.

* Create trigger on `public.listings` to auto-expire offers:
  * If a listing is marked as sold (`is_sold = true`) or deleted, auto-updates all pending and accepted offers for that listing to `'expired'`.
  * If a listing's price changes, auto-expires all pending offers for that listing.

#### [NEW] [chat_offers_test.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/tests/chat_offers_test.sql)
Add pgTAP unit tests verifying:
1. Lowball offers (<70% of listing price) are rejected.
2. The 3-offer rate limit is strictly enforced.
3. Buyer can retract pending offers, but cannot edit message metadata.
4. Seller acceptance correctly calculates the 24-hour expiration window.
5. Listing sales/price edits cascade-expire pending offers.

---

### Flutter Client Core

---

#### [MODIFY] [chat_message.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/models/chat_message.dart)
Add offer-specific serialization fields:
* `offerAmountCents` (int?)
* `offerStatus` (String?)
* `offerExpiresAt` (DateTime?)

#### [MODIFY] [supabase_service.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/services/supabase_service.dart)
Add negotiation queries:
* `sendOffer(roomId, amountCents)`: Inserts a message with `offer_amount_cents` and content `"Sent an offer for ₱..."`.
* `respondToOffer(messageId, isAccepted)`: Updates `offer_status` to `'accepted'` or `'declined'`.
* `retractOffer(messageId)`: Updates `offer_status` to `'retracted'`.
* `getOfferCount(roomId)`: Queries total offers sent in this room.

#### [NEW] [chat_offer_bubble.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/widgets/chat_offer_bubble.dart)
Create a custom design-compliant chat widget to display offers:
* Nested concentric card design matching [DESIGN.md](file:///Users/danielbiacan/Desktop/TugTog/DESIGN.md) Section 3.
* If **Pending**:
  * Shows offer details ("Offer: ₱1,200").
  * If the current user is the **seller**, displays **Accept** and **Decline** actions (using `BouncingButton`).
  * If current user is the **buyer**, shows status ("Pending Seller Response").
* If **Accepted**:
  * Displays a countdown timer showing remaining time (e.g. "Expires in 23:59:12").
  * Shows a checkout link if current user is the **buyer** ("Buy Now at Offer Price").
* If **Declined** / **Expired** / **Retracted**:
  * Displays dimmed status badge (e.g. "Declined", "Expired", "Retracted").

#### [MODIFY] [chat_room_screen.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/screens/chat_room_screen.dart)
* Render `ChatOfferBubble` in the message list builder if `message.offerAmountCents != null`.
* Add an **Offer Icon Button** next to the message input field (visible only if the current user is the buyer and has not exceeded their 3-offer limit).
* Clicking the button opens a modal sheet displaying a numeric input for custom pricing, validating it is $\ge 70\%$ of the listing price, and triggering `sendOffer`.

---

## Verification Plan

### Automated Tests
* Database: `supabase test db` (executes all pgTAP tests including RLS/triggers for offers).
* Widget: Create `test/chat_offers_widget_test.dart` and assert that:
  * Offers render with action buttons for the seller and status labels for the buyer.
  * Pressing **Accept**, **Decline**, or **Retract** fires the appropriate service methods.
  * Countdowns format correctly and tick down.
  * The "Make an Offer" sheet inputs validate amounts.
* Flutter compiler: `flutter analyze` to check static typing health.
