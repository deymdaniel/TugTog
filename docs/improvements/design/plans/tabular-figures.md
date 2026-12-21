# Fix: Timers, prices, and counters shift sideways as digits change or stack unevenly

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/tabular-figures
- **Needs new dependency**: none

## Why

In proportional fonts, a `1` is narrower than an `8`, so live timers like the escrow payment countdown, offer expiry timer, and auto-release clock shift left and right as digits change. Tabular figures (`FontFeature.tabularFigures()`) give every digit the same width so ticking timers, updating counters, and aligned price columns stay steady and line up cleanly. It is not applied globally because equal-width digits look slightly loose inside regular sentences.

## Where

All 27 affected locations across 14 files:

```dart
// lib/features/orders/presentation/widgets/phase_pending_payment.dart:125 — current
          Text(
            '$mins:$secs',
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w900,
              color: isExpired
                  ? Colors.red
                  : (widget.isDark
                        ? AppColors.darkForeground
                        : AppColors.foreground),
            ),
          ),
```

```dart
// lib/features/orders/presentation/widgets/phase_delivered.dart:143 — current
                Text(
                  'Auto-release in ${hours}h ${mins}m',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: widget.isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
```

```dart
// lib/features/chat/presentation/widgets/chat_offer_bubble.dart:215 — current
                  Text(
                    formattedPrice,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                    ),
                  ),
```

```dart
// lib/features/chat/presentation/widgets/chat_offer_bubble.dart:250 — current
                    Text(
                      'Expires in: ${_formatDuration(_timeLeft)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
```

```dart
// lib/features/orders/presentation/widgets/order_summary_panel.dart:135 — current
                      Text(
                        '₱${((listing['price_cents'] as int) / 100).toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
```

```dart
// lib/features/orders/presentation/widgets/order_summary_panel.dart:201 — current
            Text(
              '₱${((order['total_price_cents'] as int) / 100).toStringAsFixed(2)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
```

```dart
// lib/features/orders/presentation/widgets/order_summary_panel.dart:262 — current
        Text(
          '₱${(cents / 100).toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 13,
            color: isDark ? Colors.white : Colors.black,
          ),
        ),
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:905 — current
                              Text('₱${(priceCents / 100).toStringAsFixed(2)}'),
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:926 — current
                                  : Text(
                                      '~ ₱${(_shippingFeeCents / 100).toStringAsFixed(2)}',
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.orange.shade300
                                            : Colors.orange.shade800,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:956 — current
                              Text(
                                '₱${(_platformFeeCents / 100).toStringAsFixed(2)}',
                              ),
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:974 — current
                                  : Text(
                                      '₱${(totalCents / 100).toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: isDark
                                            ? AppColors.darkPrimary
                                            : AppColors.primary,
                                      ),
                                    ),
```

```dart
// lib/features/chat/presentation/widgets/offer_dialog_sheet.dart:91 — current
                  Text(
                    '₱${(widget.listingPriceCents / 100).toStringAsFixed(2)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                      fontSize: 14,
                    ),
                  ),
```

```dart
// lib/features/chat/presentation/widgets/offer_dialog_sheet.dart:112 — current
                  Text(
                    '₱${(minOfferCents / 100).toStringAsFixed(2)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                      fontSize: 14,
                    ),
                  ),
```

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:1167 — current
                  Text(
                    '₱${price.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                    ),
                  ),
```

```dart
// lib/shared/widgets/listing_card.dart:239 — current
                                        Text(
                                          '$favoriteCount',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
```

```dart
// lib/shared/widgets/listing_card.dart:322 — current
                          Text(
                            formattedPrice,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                              color: isDark
                                  ? AppColors.darkPrimary
                                  : AppColors.primary,
                            ),
                          ),
```

```dart
// lib/shared/widgets/notification_bell.dart:131 — current
                    child: Text(
                      _unreadCount > 9 ? '9+' : _unreadCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        height: 1,
                      ),
                      textAlign: TextAlign.center,
                    ),
```

```dart
// lib/features/chat/presentation/screens/chat_inbox_screen.dart:606 — current
                                child: Text(
                                  room.unreadCount > 99
                                      ? '99+'
                                      : '${room.unreadCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
```

```dart
// lib/features/scanner/presentation/widgets/queue_item_card.dart:249 — current
                          child: Text(
                            '$quantity',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              height: 1.0,
                            ),
                          ),
```

```dart
// lib/features/scanner/presentation/widgets/queue_item_card.dart:343 — current
                                Text(
                                  widget.item['price'] != null
                                      ? '₱${widget.item['price']}'
                                      : 'Price',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: widget.item['price'] != null
                                        ? (isDark
                                              ? Colors.white70
                                              : Colors.black87)
                                        : Colors.redAccent,
                                  ),
                                ),
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:1856 — current
                                    Text(
                                      '$totalQueuedQuantity items',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1345 — current
                                    Text(
                                      '$followers',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1363 — current
                                    Text(
                                      '$following',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1387 — current
                                    Text(
                                      '$likes',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1801 — current
                        Text(
                          '₱${total.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: isDark
                                ? AppColors.darkPrimary
                                : AppColors.primary,
                          ),
                        ),
```

```dart
// lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart:666 — current
                                      Text(
                                        '₱399',
                                        style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
```

```dart
// lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart:735 — current
                                          const Text(
                                            '₱3,790',
                                            style: TextStyle(
                                              fontSize: 22,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                            ),
                                          ),
```

## The fix

Add `fontFeatures: const [FontFeature.tabularFigures()]` (or `fontFeatures: [FontFeature.tabularFigures()]` inside an already-`const TextStyle`) to each `Text` widget that displays a changing timer, live counter, or aligned price/total. TugTog's `analysis_options.yaml` enables `prefer_const_constructors` and `prefer_const_literals_to_create_immutables`, so keep the list `const` whenever the enclosing `TextStyle` is not `const`.

```dart
// target pattern (non-const TextStyle)
Text(
  '$mins:$secs',
  style: TextStyle(
    fontSize: 48,
    fontWeight: FontWeight.w900,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: isExpired
        ? Colors.red
        : (widget.isDark
              ? AppColors.darkForeground
              : AppColors.foreground),
  ),
)
```

```dart
// target pattern (const TextStyle)
Text(
  '$favoriteCount',
  style: const TextStyle(
    color: Colors.white,
    fontSize: 11,
    fontWeight: FontWeight.bold,
    fontFeatures: [FontFeature.tabularFigures()],
  ),
)
```

No global `TextTheme` change is made — prose sentences containing prices stay proportional. `package:flutter/material.dart` does not require a new dependency; if `dart analyze` reports `FontFeature` as undefined in any file without `dart:ui`, add `import 'dart:ui' show FontFeature;` to that file.

## Steps

1. In `lib/features/orders/presentation/widgets/phase_pending_payment.dart`, add `fontFeatures: const [FontFeature.tabularFigures()]` to the countdown timer `Text` at line 125:

```dart
          Text(
            '$mins:$secs',
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: isExpired
                  ? Colors.red
                  : (widget.isDark
                        ? AppColors.darkForeground
                        : AppColors.foreground),
            ),
          ),
```

2. In `lib/features/orders/presentation/widgets/phase_delivered.dart`, add `fontFeatures: const [FontFeature.tabularFigures()]` to the auto-release countdown `Text` at line 143:

```dart
                Text(
                  'Auto-release in ${hours}h ${mins}m',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: widget.isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
```

3. In `lib/features/chat/presentation/widgets/chat_offer_bubble.dart`, add `fontFeatures: const [FontFeature.tabularFigures()]` to the offer price `Text` at line 215 and the expiry countdown `Text` at line 250:

```dart
                  Text(
                    formattedPrice,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                    ),
                  ),
```

```dart
                    Text(
                      'Expires in: ${_formatDuration(_timeLeft)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
```

4. In `lib/features/orders/presentation/widgets/order_summary_panel.dart`, add `fontFeatures: const [FontFeature.tabularFigures()]` to the line-item price `Text` at line 135, the `Total Paid` `Text` at line 201, and the `_buildFeeRow` amount `Text` at line 262:

```dart
                      Text(
                        '₱${((listing['price_cents'] as int) / 100).toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
```

```dart
            Text(
              '₱${((order['total_price_cents'] as int) / 100).toStringAsFixed(2)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
```

```dart
        Text(
          '₱${(cents / 100).toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 13,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: isDark ? Colors.white : Colors.black,
          ),
        ),
```

5. In `lib/features/checkout/presentation/screens/checkout_screen.dart`, add tabular figures to `Album Subtotal` (line 905), `Shipping Fee (Lalamove)` (line 926), `TugTog Protection Fee (7%)` (line 956), and `Grand Total` (line 974):

```dart
                              Text(
                                '₱${(priceCents / 100).toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
```

```dart
                                  : Text(
                                      '~ ₱${(_shippingFeeCents / 100).toStringAsFixed(2)}',
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.orange.shade300
                                            : Colors.orange.shade800,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
```

```dart
                              Text(
                                '₱${(_platformFeeCents / 100).toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
```

```dart
                                  : Text(
                                      '₱${(totalCents / 100).toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                        color: isDark
                                            ? AppColors.darkPrimary
                                            : AppColors.primary,
                                      ),
                                    ),
```

6. In `lib/features/chat/presentation/widgets/offer_dialog_sheet.dart`, add `fontFeatures: const [FontFeature.tabularFigures()]` to the `Listing Price:` value at line 91 and the `Minimum Offer (70%):` value at line 112:

```dart
                  Text(
                    '₱${(widget.listingPriceCents / 100).toStringAsFixed(2)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isDark ? Colors.white : Colors.black87,
                      fontSize: 14,
                    ),
                  ),
```

```dart
                  Text(
                    '₱${(minOfferCents / 100).toStringAsFixed(2)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                      fontSize: 14,
                    ),
                  ),
```

7. In `lib/features/listings/presentation/screens/item_details_screen.dart`, add `fontFeatures: const [FontFeature.tabularFigures()]` to the `TOTAL PRICE` `Text` at line 1167:

```dart
                  Text(
                    '₱${price.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                    ),
                  ),
```

8. In `lib/shared/widgets/listing_card.dart`, add `fontFeatures: [FontFeature.tabularFigures()]` to the favorite count badge `Text` at line 239 and `fontFeatures: const [FontFeature.tabularFigures()]` to the price `Text` at line 322:

```dart
                                        Text(
                                          '$favoriteCount',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
```

```dart
                          Text(
                            formattedPrice,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: isDark
                                  ? AppColors.darkPrimary
                                  : AppColors.primary,
                            ),
                          ),
```

9. In `lib/shared/widgets/notification_bell.dart`, add `fontFeatures: [FontFeature.tabularFigures()]` to the unread badge count `Text` at line 131:

```dart
                    child: Text(
                      _unreadCount > 9 ? '9+' : _unreadCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        height: 1,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                      textAlign: TextAlign.center,
                    ),
```

10. In `lib/features/chat/presentation/screens/chat_inbox_screen.dart`, add `fontFeatures: [FontFeature.tabularFigures()]` to the unread message count badge `Text` at line 606:

```dart
                                child: Text(
                                  room.unreadCount > 99
                                      ? '99+'
                                      : '${room.unreadCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
```

11. In `lib/features/scanner/presentation/widgets/queue_item_card.dart`, add `fontFeatures: [FontFeature.tabularFigures()]` to the quantity badge `Text` at line 249 and `fontFeatures: const [FontFeature.tabularFigures()]` to the inline price chip `Text` at line 343:

```dart
                          child: Text(
                            '$quantity',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              height: 1.0,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
```

```dart
                                Text(
                                  widget.item['price'] != null
                                      ? '₱${widget.item['price']}'
                                      : 'Price',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                    color: widget.item['price'] != null
                                        ? (isDark
                                              ? Colors.white70
                                              : Colors.black87)
                                        : Colors.redAccent,
                                  ),
                                ),
```

12. In `lib/features/scanner/presentation/screens/scan_listing_screen.dart`, add `fontFeatures: [FontFeature.tabularFigures()]` to the queued items counter `Text` at line 1856:

```dart
                                    Text(
                                      '$totalQueuedQuantity items',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
```

13. In `lib/features/profile/presentation/screens/profile_screen.dart`, add `fontFeatures: [FontFeature.tabularFigures()]` to the followers (line 1345), following (line 1363), and likes (line 1387) counters, and `fontFeatures: const [FontFeature.tabularFigures()]` to the order history total price `Text` at line 1801:

```dart
                                    Text(
                                      '$followers',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
```

```dart
                                    Text(
                                      '$following',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
```

```dart
                                    Text(
                                      '$likes',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
```

```dart
                        Text(
                          '₱${total.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: isDark
                                ? AppColors.darkPrimary
                                : AppColors.primary,
                          ),
                        ),
```

14. In `lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart`, add `fontFeatures: [FontFeature.tabularFigures()]` to the Monthly price `Text` at line 666 and the Yearly price `Text` at line 735:

```dart
                                      Text(
                                        '₱399',
                                        style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
```

```dart
                                          const Text(
                                            '₱3,790',
                                            style: TextStyle(
                                              fontSize: 22,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
```

## Check it

`dart analyze` exits clean.

Run each file-scoped check and confirm the exact count:

- `grep -c "tabularFigures" lib/features/orders/presentation/widgets/phase_pending_payment.dart` → `1`
- `grep -c "tabularFigures" lib/features/orders/presentation/widgets/phase_delivered.dart` → `1`
- `grep -c "tabularFigures" lib/features/chat/presentation/widgets/chat_offer_bubble.dart` → `2`
- `grep -c "tabularFigures" lib/features/orders/presentation/widgets/order_summary_panel.dart` → `3`
- `grep -c "tabularFigures" lib/features/checkout/presentation/screens/checkout_screen.dart` → `4`
- `grep -c "tabularFigures" lib/features/chat/presentation/widgets/offer_dialog_sheet.dart` → `2`
- `grep -c "tabularFigures" lib/features/listings/presentation/screens/item_details_screen.dart` → `1`
- `grep -c "tabularFigures" lib/shared/widgets/listing_card.dart` → `2`
- `grep -c "tabularFigures" lib/shared/widgets/notification_bell.dart` → `1`
- `grep -c "tabularFigures" lib/features/chat/presentation/screens/chat_inbox_screen.dart` → `1`
- `grep -c "tabularFigures" lib/features/scanner/presentation/widgets/queue_item_card.dart` → `2`
- `grep -c "tabularFigures" lib/features/scanner/presentation/screens/scan_listing_screen.dart` → `1`
- `grep -c "tabularFigures" lib/features/profile/presentation/screens/profile_screen.dart` → `4`
- `grep -c "tabularFigures" lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart` → `2`

## Don't touch

- `lib/app/theme/app_theme.dart` — tabular figures must not be enabled globally on `TextTheme`, because equal-width digits look loose inside normal sentences.
- `lib/features/orders/presentation/widgets/phase_paid_escrow.dart` — the escrow amount sits inside a prose sentence, so it stays proportional.
- `lib/features/checkout/presentation/screens/checkout_screen.dart` line 381 — the price-update alert message sits inside a prose sentence.
- `lib/features/chat/presentation/widgets/offer_dialog_sheet.dart` line 172 — the validation error message sits inside a prose sentence.
- `lib/features/profile/presentation/screens/reviews_screen.dart` line 191 — `'Grading Accuracy: $gradingAccuracy/5'` is a static label inside a review card.
- `lib/features/orders/presentation/widgets/order_summary_panel.dart` line 240 — the Order ID already uses `fontFamily: 'monospace'`.
- `lib/features/scanner/presentation/widgets/price_input_sheet.dart` — editable `TextField`, not a changing display or stacked column.
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that ticking countdowns, live counters, and price breakdowns now use equal-width digits so they stay steady when numbers change and line up cleanly in totals. Point them to an active pending-payment order countdown (or the checkout fee summary) to see the difference.
