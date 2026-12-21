# Fix: Prices, totals, and counts ignore the user's locale formatting

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/format-numbers-for-humans
- **Needs new dependency**: `intl` — provides `NumberFormat` (`decimalPatternDigits`, `simpleCurrency`, and `compact`) to format counts, prices, and social stats according to the user's locale.

## Why

Raw numbers like `₱12345.00` or `12345` are hard to scan because they have no grouping separators and ignore how the user's region writes numbers (`1,234.50` in the US/PH, `1.234,50` in Germany, `1 234,50` in France). Across TugTog, listing prices, checkout subtotals, escrow amounts, offer amounts, review counts, social counters, and scanner queue totals are rendered with raw `.toStringAsFixed(2)` or bare string interpolation. Routing every user-facing "how much" number through `NumberFormat` from `intl` makes prices, totals, and counts immediately readable for every locale.

## Where

Every affected location across `lib/` (36 locations across 14 files):

```dart
// lib/shared/widgets/listing_card.dart:69 — current
    final formattedPrice = '₱${price.toStringAsFixed(2)}';
```

```dart
// lib/features/chat/data/chat_repository.dart:143-148 — current
    final amountStr = (amountCents / 100).toStringAsFixed(2);
    await _client.from('messages').insert({
      'room_id': roomId,
      'sender_id': currentUserId,
      'content': 'Sent an offer for ₱$amountStr',
      'offer_amount_cents': amountCents,
    });
```

```dart
// lib/features/chat/presentation/screens/chat_room_screen.dart:258 — current
                              '₱${((_listingData!['price_cents'] ?? 0) / 100).toStringAsFixed(2)}',
```

```dart
// lib/features/chat/presentation/widgets/chat_offer_bubble.dart:147 — current
    final formattedPrice = '₱${(offerAmount / 100).toStringAsFixed(2)}';
```

```dart
// lib/features/chat/presentation/widgets/offer_dialog_sheet.dart:92 — current
                    '₱${(widget.listingPriceCents / 100).toStringAsFixed(2)}',
```

```dart
// lib/features/chat/presentation/widgets/offer_dialog_sheet.dart:113 — current
                    '₱${(minOfferCents / 100).toStringAsFixed(2)}',
```

```dart
// lib/features/chat/presentation/widgets/offer_dialog_sheet.dart:172 — current
                    return 'Offer must be at least ₱${(minOfferCents / 100).toStringAsFixed(2)}';
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:381 — current
                    'The seller just updated the price to ₱${(newPrice / 100).toStringAsFixed(2)}. Please review your new total before paying.',
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:905 — current
                              Text('₱${(priceCents / 100).toStringAsFixed(2)}'),
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:927 — current
                                      '~ ₱${(_shippingFeeCents / 100).toStringAsFixed(2)}',
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:957 — current
                                '₱${(_platformFeeCents / 100).toStringAsFixed(2)}',
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:975 — current
                                      '₱${(totalCents / 100).toStringAsFixed(2)}',
```

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:1004 — current
                                                  '($_totalReviews)',
```

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:1168 — current
                    '₱${price.toStringAsFixed(2)}',
```

```dart
// lib/features/orders/presentation/widgets/order_summary_panel.dart:136 — current
                        '₱${((listing['price_cents'] as int) / 100).toStringAsFixed(2)}',
```

```dart
// lib/features/orders/presentation/widgets/order_summary_panel.dart:202 — current
              '₱${((order['total_price_cents'] as int) / 100).toStringAsFixed(2)}',
```

```dart
// lib/features/orders/presentation/widgets/order_summary_panel.dart:263 — current
          '₱${(cents / 100).toStringAsFixed(2)}',
```

```dart
// lib/features/orders/presentation/widgets/phase_paid_escrow.dart:56-58 — current
          widget.isSeller
              ? 'The buyer has secured ₱${price.toStringAsFixed(2)} in escrow. You may now pack the item and dispatch it via Lalamove.'
              : '₱${price.toStringAsFixed(2)} is locked in escrow. The seller has been notified to dispatch the item.',
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1298 — current
                                                'View $_reviewsCount reviews',
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1318 — current
                                                    '($_reviewsCount reviews)',
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1346 — current
                                      '$followers',
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1364 — current
                                      '$following',
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1388 — current
                                      '$likes',
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1802 — current
                          '₱${total.toStringAsFixed(2)}',
```

```dart
// lib/features/scanner/presentation/widgets/queue_item_card.dart:250 — current
                            '$quantity',
```

```dart
// lib/features/scanner/presentation/widgets/queue_item_card.dart:345 — current
                                  widget.item['price'] != null
                                      ? '₱${widget.item['price']}'
                                      : 'Price',
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:736 — current
        submitLabel: 'APPLY TO ${_selectedIndexes.length} ITEMS',
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:1857 — current
                                      '$totalQueuedQuantity items',
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:2099 — current
                                      '$totalManualQuantity items',
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:2436 — current
                                          'List $totalQuantity Items',
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:2605 — current
          message: 'Successfully published $totalCopies listings!',
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:2771 — current
                                  : 'SAVE CURRENT QUEUE AS DRAFT ($totalItems)',
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:2921 — current
                                                  '$total items • Saved ${updatedAt != null ? _formatTimestamp(updatedAt) : "unknown"}',
```

```dart
// lib/features/chat/presentation/screens/chat_inbox_screen.dart:589 — current
                              label: '${room.unreadCount} unread messages',
```

```dart
// lib/features/chat/presentation/screens/chat_inbox_screen.dart:609 — current
                                      : '${room.unreadCount}',
```

```dart
// lib/shared/widgets/notification_bell.dart:92 — current
        ? 'Notifications, $_unreadCount unread'
```

## The fix

Add the `intl` package and introduce the article's `NumX` extension on `num` in `lib/core/utils/num_extensions.dart` (matching the existing `lib/core/utils/device_performance.dart` location):

```dart
// target: lib/core/utils/num_extensions.dart
import 'package:intl/intl.dart';

extension NumX on num {
  String humanizedCount({
    int? decimalDigits,
  }) {
    return NumberFormat.decimalPatternDigits(
      decimalDigits: decimalDigits,
    ).format(this);
  }

  String humanizedCurrency(String code) {
    return NumberFormat.simpleCurrency(
      name: code,
    ).format(this);
  }

  String humanizedCompact() {
    return NumberFormat.compact().format(this);
  }
}
```

Then replace every location in **Where** using the matching method from `NumX`:
- **Currency (PHP):** `.humanizedCurrency('PHP')` (replaces manual `'₱${...toStringAsFixed(2)}'`)
- **Exact counts (reviews, items, drafts, queue badges, unread accessibility labels):** `.humanizedCount()`
- **Social stats (followers, following, likes):** `.humanizedCompact()`

Rule from the article: if the user reads it as "how much", format. If they read it as "which one" (IDs, coordinates, years, phone numbers, license plates, timers), skip.

No existing file in `lib/` uses `NumberFormat` yet; `lib/core/utils/num_extensions.dart` becomes the single exemplar.

## Steps

1. Add `intl` to `pubspec.yaml` under `dependencies:` (after `sentry_flutter: ^10.9.0`):

```yaml
# pubspec.yaml — target
  marionette_flutter: ^0.6.0
  sentry_flutter: ^10.9.0
  intl: ^0.20.2
```

   Then run `flutter pub get` so `package:intl/intl.dart` resolves.

2. Create `lib/core/utils/num_extensions.dart` with the exact contents:

```dart
import 'package:intl/intl.dart';

extension NumX on num {
  String humanizedCount({
    int? decimalDigits,
  }) {
    return NumberFormat.decimalPatternDigits(
      decimalDigits: decimalDigits,
    ).format(this);
  }

  String humanizedCurrency(String code) {
    return NumberFormat.simpleCurrency(
      name: code,
    ).format(this);
  }

  String humanizedCompact() {
    return NumberFormat.compact().format(this);
  }
}
```

3. Edit `lib/shared/widgets/listing_card.dart` — add the import and replace line 69:

   Import block:
```dart
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/shared/widgets/interactive_card.dart';
```

   Line 69:
```dart
    final formattedPrice = price.humanizedCurrency('PHP');
```

4. Edit `lib/features/chat/data/chat_repository.dart` — add the import and replace lines 143-148:

   Import block:
```dart
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/features/chat/domain/chat_message.dart';
import 'package:tugtog/features/chat/domain/chat_room.dart';
```

   Lines 143-148:
```dart
    final amountStr = (amountCents / 100).humanizedCurrency('PHP');
    await _client.from('messages').insert({
      'room_id': roomId,
      'sender_id': currentUserId,
      'content': 'Sent an offer for $amountStr',
      'offer_amount_cents': amountCents,
    });
```

5. Edit `lib/features/chat/presentation/screens/chat_room_screen.dart` — add the import and replace line 258:

   Import block:
```dart
import 'package:tugtog/features/chat/presentation/widgets/chat_offer_bubble.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
```

   Line 258:
```dart
                              (((_listingData!['price_cents'] as num?) ?? 0) /
                                      100)
                                  .humanizedCurrency('PHP'),
```

6. Edit `lib/features/chat/presentation/widgets/chat_offer_bubble.dart` — add the import and replace line 147:

   Import block:
```dart
import 'package:tugtog/features/chat/data/chat_repository.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
```

   Line 147:
```dart
    final formattedPrice = (offerAmount / 100).humanizedCurrency('PHP');
```

7. Edit `lib/features/chat/presentation/widgets/offer_dialog_sheet.dart` — add the import and replace lines 92, 113, and 172:

   Import block:
```dart
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/features/chat/data/chat_repository.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
```

   Line 92:
```dart
                    (widget.listingPriceCents / 100).humanizedCurrency('PHP'),
```

   Line 113:
```dart
                    (minOfferCents / 100).humanizedCurrency('PHP'),
```

   Line 172:
```dart
                    return 'Offer must be at least ${(minOfferCents / 100).humanizedCurrency('PHP')}';
```

8. Edit `lib/features/checkout/presentation/screens/checkout_screen.dart` — add the import and replace lines 381, 905, 927, 957, and 975:

   Import block:
```dart
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/navigation/app_routes.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
```

   Line 381:
```dart
                    'The seller just updated the price to ${(newPrice / 100).humanizedCurrency('PHP')}. Please review your new total before paying.',
```

   Line 905:
```dart
                              Text((priceCents / 100).humanizedCurrency('PHP')),
```

   Line 927:
```dart
                                      '~ ${(_shippingFeeCents / 100).humanizedCurrency('PHP')}',
```

   Line 957:
```dart
                                (_platformFeeCents / 100).humanizedCurrency('PHP'),
```

   Line 975:
```dart
                                      (totalCents / 100).humanizedCurrency('PHP'),
```

9. Edit `lib/features/listings/presentation/screens/item_details_screen.dart` — add the import and replace lines 1004 and 1168:

   Import block:
```dart
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
```

   Line 1004:
```dart
                                                  '(${_totalReviews.humanizedCount()})',
```

   Line 1168:
```dart
                    price.humanizedCurrency('PHP'),
```

10. Edit `lib/features/orders/presentation/widgets/order_summary_panel.dart` — add the import and replace lines 136, 202, and 263:

    Import block:
```dart
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
```

    Line 136:
```dart
                        ((listing['price_cents'] as int) / 100)
                            .humanizedCurrency('PHP'),
```

    Line 202:
```dart
              ((order['total_price_cents'] as int) / 100)
                  .humanizedCurrency('PHP'),
```

    Line 263:
```dart
          (cents / 100).humanizedCurrency('PHP'),
```

11. Edit `lib/features/orders/presentation/widgets/phase_paid_escrow.dart` — add the import and replace lines 57-58:

    Import block:
```dart
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
```

    Lines 56-58:
```dart
          widget.isSeller
              ? 'The buyer has secured ${price.humanizedCurrency('PHP')} in escrow. You may now pack the item and dispatch it via Lalamove.'
              : '${price.humanizedCurrency('PHP')} is locked in escrow. The seller has been notified to dispatch the item.',
```

12. Edit `lib/features/profile/presentation/screens/profile_screen.dart` — add the import and replace lines 1298, 1318, 1346, 1364, 1388, and 1802:

    Import block:
```dart
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
```

    Line 1298:
```dart
                                                'View ${_reviewsCount.humanizedCount()} reviews',
```

    Line 1318:
```dart
                                                    '(${_reviewsCount.humanizedCount()} reviews)',
```

    Line 1346:
```dart
                                      followers.humanizedCompact(),
```

    Line 1364:
```dart
                                      following.humanizedCompact(),
```

    Line 1388:
```dart
                                      likes.humanizedCompact(),
```

    Line 1802:
```dart
                          total.humanizedCurrency('PHP'),
```

13. Edit `lib/features/scanner/presentation/widgets/queue_item_card.dart` — add the import and replace lines 250 and 345:

    Import block:
```dart
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
```

    Line 250:
```dart
                            quantity.humanizedCount(),
```

    Line 344-346:
```dart
                                  widget.item['price'] != null
                                      ? (widget.item['price'] is num
                                                ? widget.item['price'] as num
                                                : num.tryParse(
                                                        widget.item['price']
                                                            .toString(),
                                                      ) ??
                                                      0)
                                            .humanizedCurrency('PHP')
                                      : 'Price',
```

14. Edit `lib/features/scanner/presentation/screens/scan_listing_screen.dart` — add the import and replace lines 736, 1857, 2099, 2436, 2605, 2771, and 2921:

    Import block:
```dart
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/shared/widgets/app_snackbar.dart';
```

    Line 736:
```dart
        submitLabel: 'APPLY TO ${_selectedIndexes.length.humanizedCount()} ITEMS',
```

    Line 1857:
```dart
                                      '${totalQueuedQuantity.humanizedCount()} items',
```

    Line 2099:
```dart
                                      '${totalManualQuantity.humanizedCount()} items',
```

    Line 2436:
```dart
                                          'List ${totalQuantity.humanizedCount()} Items',
```

    Line 2605:
```dart
          message:
              'Successfully published ${totalCopies.humanizedCount()} listings!',
```

    Line 2771:
```dart
                                  : 'SAVE CURRENT QUEUE AS DRAFT (${totalItems.humanizedCount()})',
```

    Line 2921:
```dart
                                                  '${(total as num).humanizedCount()} items • Saved ${updatedAt != null ? _formatTimestamp(updatedAt) : "unknown"}',
```

15. Edit `lib/features/chat/presentation/screens/chat_inbox_screen.dart` — add the import and replace lines 589 and 609:

    Import block:
```dart
import 'package:tugtog/features/chat/data/chat_repository.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/shared/widgets/empty_state_view.dart';
```

    Line 589:
```dart
                              label:
                                  '${room.unreadCount.humanizedCount()} unread messages',
```

    Line 609:
```dart
                                      : room.unreadCount.humanizedCount(),
```

16. Edit `lib/shared/widgets/notification_bell.dart` — add the import and replace line 92:

    Import block:
```dart
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/navigation/app_routes.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/shared/widgets/app_snackbar.dart';
```

    Line 92:
```dart
        ? 'Notifications, ${_unreadCount.humanizedCount()} unread'
```

## Check it

`dart analyze` exits clean. Run these file-scoped checks:

- `grep -c "intl:" pubspec.yaml` → `1`
- `grep -c "extension NumX on num" lib/core/utils/num_extensions.dart` → `1`
- `grep -c "humanizedCurrency" lib/shared/widgets/listing_card.dart` → `1`
- `grep -c "toStringAsFixed" lib/shared/widgets/listing_card.dart` → `0`
- `grep -c "humanizedCurrency" lib/features/chat/data/chat_repository.dart` → `1`
- `grep -c "toStringAsFixed" lib/features/chat/data/chat_repository.dart` → `0`
- `grep -c "humanizedCurrency" lib/features/chat/presentation/screens/chat_room_screen.dart` → `1`
- `grep -c "toStringAsFixed" lib/features/chat/presentation/screens/chat_room_screen.dart` → `0`
- `grep -c "humanizedCurrency" lib/features/chat/presentation/widgets/chat_offer_bubble.dart` → `1`
- `grep -c "toStringAsFixed" lib/features/chat/presentation/widgets/chat_offer_bubble.dart` → `0`
- `grep -c "humanizedCurrency" lib/features/chat/presentation/widgets/offer_dialog_sheet.dart` → `3`
- `grep -c "toStringAsFixed" lib/features/chat/presentation/widgets/offer_dialog_sheet.dart` → `0`
- `grep -c "humanizedCurrency" lib/features/checkout/presentation/screens/checkout_screen.dart` → `5`
- `grep -c "toStringAsFixed" lib/features/checkout/presentation/screens/checkout_screen.dart` → `0`
- `grep -c "humanizedCurrency" lib/features/listings/presentation/screens/item_details_screen.dart` → `1`
- `grep -c "humanizedCount" lib/features/listings/presentation/screens/item_details_screen.dart` → `1`
- `grep -c "humanizedCurrency" lib/features/orders/presentation/widgets/order_summary_panel.dart` → `3`
- `grep -c "toStringAsFixed" lib/features/orders/presentation/widgets/order_summary_panel.dart` → `0`
- `grep -c "humanizedCurrency" lib/features/orders/presentation/widgets/phase_paid_escrow.dart` → `2`
- `grep -c "toStringAsFixed" lib/features/orders/presentation/widgets/phase_paid_escrow.dart` → `0`
- `grep -c "humanizedCurrency" lib/features/profile/presentation/screens/profile_screen.dart` → `1`
- `grep -c "humanizedCount" lib/features/profile/presentation/screens/profile_screen.dart` → `2`
- `grep -c "humanizedCompact" lib/features/profile/presentation/screens/profile_screen.dart` → `3`
- `grep -c "toStringAsFixed" lib/features/profile/presentation/screens/profile_screen.dart` → `0`
- `grep -c "humanizedCount" lib/features/scanner/presentation/widgets/queue_item_card.dart` → `1`
- `grep -c "humanizedCurrency" lib/features/scanner/presentation/widgets/queue_item_card.dart` → `1`
- `grep -c "humanizedCount" lib/features/scanner/presentation/screens/scan_listing_screen.dart` → `7`
- `grep -c "humanizedCount" lib/features/chat/presentation/screens/chat_inbox_screen.dart` → `2`
- `grep -c "humanizedCount" lib/shared/widgets/notification_bell.dart` → `1`

## Don't touch

- `lib/features/listings/presentation/screens/item_details_screen.dart:1200-1205` — `initialPrice` uses `.toStringAsFixed(0)` to pre-fill a `TextFormField`, not to render a display label.
- `lib/features/profile/presentation/screens/edit_profile_screen.dart:691` — geographic coordinates (`_latitude`, `_longitude`) are location identifiers, not amounts or counts.
- `lib/features/orders/presentation/widgets/order_summary_panel.dart:169` — `DateTime.parse(...).toLocal().toString().substring(0, 16)` is date/time formatting (separate rule).
- `lib/features/profile/presentation/screens/profile_screen.dart:1813` — order ID `#...` is an identifier ("which one").
- `lib/features/orders/presentation/widgets/phase_shipped.dart:77,83` — license plate and driver phone number are identifiers ("which one").
- `lib/features/listings/presentation/screens/item_details_screen.dart:765` — release year (`Year: $year`) is an identifier ("which one").
- `lib/features/chat/presentation/widgets/chat_offer_bubble.dart:96-98,372`, `lib/features/chat/presentation/screens/chat_room_screen.dart:646`, `lib/features/orders/presentation/widgets/phase_delivered.dart:92-95`, and `lib/features/orders/presentation/widgets/phase_pending_payment.dart:84-87` — countdown timers and clock minutes are time displays, not quantities.
- `lib/features/explore/presentation/widgets/saved_searches_sheet.dart:115` (`'${savedSearches.length}/3'`) and `lib/features/profile/presentation/screens/reviews_screen.dart:191` (`'Grading Accuracy: $gradingAccuracy/5'`) — small fixed-cap ratio indicators (max 3 and max 5).
- `lib/shared/widgets/notification_bell.dart:132` (`_unreadCount > 9 ? '9+' : _unreadCount.toString()`) — capped to single digits (`1`–`9`) or `9+`, so grouping separators never apply to the visual badge.
- `lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart` — static preview copy and hardcoded paywall pricing strings (`'₱399'`, `'₱3,790'`, `'Save ₱998'`).
- `lib/core/services/supabase_service.dart:245` and `lib/features/scanner/presentation/screens/scan_listing_screen.dart:2532` — numeric serialization for database writes, not UI display.
- `prefixText: '₱ '` in `lib/features/listings/presentation/screens/listing_form_screen.dart`, `lib/features/scanner/presentation/widgets/price_input_sheet.dart`, and `lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` — static input prefixes.
- No new dependencies unless declared in the header (`intl` only).
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Every price, fee, offer, escrow amount, review count, queue total, and social counter in the app now formats cleanly for the user's locale with proper separators, currency formatting, and compact `K`/`M` counts for followers, following, and likes. Open any listing card in the feed or the checkout fee summary to see locale-formatted peso prices, or open a profile screen to see compact social counts and formatted review counts.
