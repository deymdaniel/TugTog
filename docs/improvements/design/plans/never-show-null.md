# Fix: Never show "null" or blank spots where API values belong

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/never-show-null
- **Needs new dependency**: none

## Why

When a field returned by Supabase comes back `null`, as the literal string `"null"`, or as an empty string `""`, rendering it directly with `toString()`, interpolation, or a bare `?? '...'` fallback can leave the word `null` or an empty gap sitting on screen. Across TugTog, there is currently no shared `String?` guard (`orPlaceholder` / `isUsable` / `!= 'null'`), so order details, rider cards, listing cards, chat rows, notifications, reviews, and profile screens each handle missing values inconsistently. Adding one shared `String?` extension and applying it to those display sites ensures users always see a clean fallback label (or nothing at all when an optional field is hidden).

## Where

Every affected location verified in `lib/` (17 locations across 11 files):

```dart
// lib/features/orders/presentation/widgets/phase_shipped.dart:27-29 — current
        Text(
          'Courier: ${order['courier_name'] ?? 'Lalamove'}\nTracking No: ${order['tracking_number'] ?? 'Pending'}',
          textAlign: TextAlign.center,
```

```dart
// lib/features/orders/presentation/widgets/phase_shipped.dart:37-38, 67-70 — current
        if (order['shipping_driver_name'] != null &&
            order['shipping_driver_name'].toString().isNotEmpty) ...[
// ...
                    Text(
                      order['shipping_driver_name'] as String? ?? '',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
```

```dart
// lib/features/orders/presentation/widgets/phase_shipped.dart:74-85 — current
                if (order['shipping_driver_plate'] != null &&
                    order['shipping_driver_plate'].toString().isNotEmpty)
                  Text(
                    'Plate: ${order['shipping_driver_plate']}',
                    style: const TextStyle(fontSize: 12),
                  ),
                if (order['shipping_driver_phone'] != null &&
                    order['shipping_driver_phone'].toString().isNotEmpty)
                  Text(
                    'Contact: ${order['shipping_driver_phone']}',
                    style: const TextStyle(fontSize: 12),
                  ),
```

```dart
// lib/features/orders/presentation/widgets/order_summary_panel.dart:114-127 — current
                            Text(
                              listing['title'] as String? ?? 'Unknown Item',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              listing['artist'] as String? ?? 'Unknown Artist',
                              style: TextStyle(
```

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:416-421 — current
    final title = _listingData['title'] as String? ?? 'Unknown Title';
    final artist = _listingData['artist'] as String? ?? 'Unknown Artist';
    final mediaType = _listingData['media_type'] as String? ?? 'CD';
    final grade = _listingData['condition_grade'] as String? ?? 'VG+';
    final method =
        _listingData['grading_method'] as String? ?? 'Visual Grade Only';
```

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:874-887 — current
                      if (_listingData['notes'] != null &&
                          _listingData['notes'].toString().isNotEmpty) ...[
                        const Text(
                          'SELLER NOTES',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _listingData['notes'].toString(),
```

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:958-960 — current
                                      Text(
                                        '@${_listingData['profiles']?['username'] ?? 'unknown'}',
                                        style: const TextStyle(
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:686-709 — current
                                Text(
                                  _listingData['title'] as String? ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  _listingData['artist'] as String? ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Media Type: ${_listingData['media_type']}',
```

```dart
// lib/features/chat/presentation/screens/chat_room_screen.dart:157, 247-249 — current
    final otherName = widget.room.otherMember?['username'] as String? ?? 'User';
// ...
                            Text(
                              _listingData!['title'] as String? ?? '',
                              style: const TextStyle(
```

```dart
// lib/features/chat/presentation/screens/chat_inbox_screen.dart:371, 376-377, 545-547 — current
                  final otherName = room.otherMember?['username'] ?? 'User';
// ...
                  final String listingTitle =
                      listing?['title'] as String? ?? 'Listing';
// ...
                                      child: Text(
                                        room.lastMessageContent ??
                                            'No messages yet',
```

```dart
// lib/features/profile/presentation/screens/reviews_screen.dart:95, 164-166 — current
                final reviewerName = reviewer?['username'] as String? ?? 'User';
// ...
                        if (comment != null && comment.isNotEmpty) ...[
                          Text(comment, style: const TextStyle(fontSize: 13)),
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1169-1171 — current
      final String username = _targetUsername ?? 'Collector';
      final String bio =
          _targetBio ?? 'Avid music collector and TugTog member.';
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:1665-1670 — current
          final String title = listing?['title'] as String? ?? 'Physical Media';
          final String artist =
              listing?['artist'] as String? ?? 'Various Artists';
          final String? coverUrl = listing?['cover_art_url'] as String?;
          final String mediaType = listing?['media_type'] as String? ?? 'CD';
          final String status = order['status'] as String? ?? 'pending_payment';
```

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1759 — current
              final username = seller['username'] as String? ?? 'seller';
```

```dart
// lib/features/notifications/presentation/screens/notifications_screen.dart:409-410, 424-425 — current
                          child: Text(
                            n['title'] as String? ?? 'Notification',
// ...
                    _buildMessageWithBold(
                      n['message'] as String? ?? '',
```

```dart
// lib/shared/widgets/listing_card.dart:53-57, 62-65 — current
    final title = listing['title'] as String? ?? '';
    final artist = listing['artist'] as String? ?? '';
    final mediaType = listing['media_type'] as String? ?? 'CD';

    String grade = listing['condition_grade'] as String? ?? 'VG+';
    if (grade.contains('(') && grade.contains(')')) {
      grade = grade.split('(').last.replaceAll(')', '').trim();
    }

    final profiles = listing['profiles'] as Map?;
    final sellerName = profiles != null
        ? (profiles['username'] as String? ?? 'seller')
        : 'seller';
```

```dart
// lib/features/scanner/presentation/widgets/queue_item_card.dart:65, 85 — current
    final String fullTitle = result['title'] as String? ?? 'Unknown Release';
// ...
    final String rawCondition = widget.item['condition'] as String? ?? 'Grade';
```

## The fix

Create a single shared extension matching the article verbatim at `lib/core/extensions/string_extensions.dart`:

```dart
// lib/core/extensions/string_extensions.dart
extension StringX on String? {
  bool get isUsable {
    return this != null && this!.isNotEmpty && this != 'null';
  }

  String orPlaceholder([String placeholder = '-']) {
    if (!isUsable) return placeholder;

    return this!;
  }
}
```

Use it everywhere an API-backed value is displayed:
- When a fallback label is wanted: `(value?.toString()).orPlaceholder('Fallback')` or `value.orPlaceholder('Fallback')` (defaults to `'-'`).
- When an optional widget should be hidden instead of showing a placeholder: `if (value.isUsable) ...`
- When objects in a chain can be null, wrap the whole expression in parentheses so `orPlaceholder()` always runs even if an intermediate object is null: `(map?['field']?.toString()).orPlaceholder()`.

## Steps

1. Create `lib/core/extensions/string_extensions.dart` with:
   ```dart
   extension StringX on String? {
     bool get isUsable {
       return this != null && this!.isNotEmpty && this != 'null';
     }

     String orPlaceholder([String placeholder = '-']) {
       if (!isUsable) return placeholder;

       return this!;
     }
   }
   ```

2. Update `lib/features/orders/presentation/widgets/phase_shipped.dart`:
   - Add import: `import 'package:tugtog/core/extensions/string_extensions.dart';`
   - Replace lines 27-28:
     ```dart
     Text(
       'Courier: ${(order['courier_name']?.toString()).orPlaceholder('Lalamove')}\nTracking No: ${(order['tracking_number']?.toString()).orPlaceholder('Pending')}',
       textAlign: TextAlign.center,
     ```
   - Replace lines 37-38:
     ```dart
     if ((order['shipping_driver_name']?.toString()).isUsable) ...[
     ```
   - Replace lines 67-70:
     ```dart
     Text(
       (order['shipping_driver_name']?.toString()).orPlaceholder(),
       style: const TextStyle(fontWeight: FontWeight.bold),
     ),
     ```
   - Replace lines 74-85:
     ```dart
     if ((order['shipping_driver_plate']?.toString()).isUsable)
       Text(
         'Plate: ${(order['shipping_driver_plate']?.toString()).orPlaceholder()}',
         style: const TextStyle(fontSize: 12),
       ),
     if ((order['shipping_driver_phone']?.toString()).isUsable)
       Text(
         'Contact: ${(order['shipping_driver_phone']?.toString()).orPlaceholder()}',
         style: const TextStyle(fontSize: 12),
       ),
     ```

3. Update `lib/features/orders/presentation/widgets/order_summary_panel.dart`:
   - Add import: `import 'package:tugtog/core/extensions/string_extensions.dart';`
   - Replace line 115:
     ```dart
     (listing['title'] as String?).orPlaceholder('Unknown Item'),
     ```
   - Replace line 126:
     ```dart
     (listing['artist'] as String?).orPlaceholder('Unknown Artist'),
     ```

4. Update `lib/features/listings/presentation/screens/item_details_screen.dart`:
   - Add import: `import 'package:tugtog/core/extensions/string_extensions.dart';`
   - Replace lines 416-421:
     ```dart
     final title = (_listingData['title'] as String?).orPlaceholder('Unknown Title');
     final artist = (_listingData['artist'] as String?).orPlaceholder('Unknown Artist');
     final mediaType = (_listingData['media_type'] as String?).orPlaceholder('CD');
     final grade = (_listingData['condition_grade'] as String?).orPlaceholder('VG+');
     final method =
         (_listingData['grading_method'] as String?).orPlaceholder('Visual Grade Only');
     ```
   - Replace lines 874-875 and 886:
     ```dart
     if ((_listingData['notes']?.toString()).isUsable) ...[
     // ...
     Text(
       (_listingData['notes']?.toString()).orPlaceholder(),
     ```
   - Replace line 959:
     ```dart
     '@${(_listingData['profiles']?['username']?.toString()).orPlaceholder('unknown')}',
     ```

5. Update `lib/features/checkout/presentation/screens/checkout_screen.dart`:
   - Add import: `import 'package:tugtog/core/extensions/string_extensions.dart';`
   - Replace line 687:
     ```dart
     (_listingData['title'] as String?).orPlaceholder(),
     ```
   - Replace line 696:
     ```dart
     (_listingData['artist'] as String?).orPlaceholder(),
     ```
   - Replace line 708:
     ```dart
     'Media Type: ${(_listingData['media_type']?.toString()).orPlaceholder()}',
     ```

6. Update `lib/features/chat/presentation/screens/chat_room_screen.dart`:
   - Add import: `import 'package:tugtog/core/extensions/string_extensions.dart';`
   - Replace line 157:
     ```dart
     final otherName = (widget.room.otherMember?['username'] as String?).orPlaceholder('User');
     ```
   - Replace line 248:
     ```dart
     (_listingData!['title'] as String?).orPlaceholder(),
     ```

7. Update `lib/features/chat/presentation/screens/chat_inbox_screen.dart`:
   - Add import: `import 'package:tugtog/core/extensions/string_extensions.dart';`
   - Replace line 371:
     ```dart
     final otherName = (room.otherMember?['username']?.toString()).orPlaceholder('User');
     ```
   - Replace lines 376-377:
     ```dart
     final String listingTitle =
         (listing?['title'] as String?).orPlaceholder('Listing');
     ```
   - Replace lines 546-547:
     ```dart
     room.lastMessageContent.orPlaceholder('No messages yet'),
     ```

8. Update `lib/features/profile/presentation/screens/reviews_screen.dart`:
   - Add import: `import 'package:tugtog/core/extensions/string_extensions.dart';`
   - Replace line 95:
     ```dart
     final reviewerName = (reviewer?['username'] as String?).orPlaceholder('User');
     ```
   - Replace line 164:
     ```dart
     if (comment.isUsable) ...[
     ```

9. Update `lib/features/profile/presentation/screens/profile_screen.dart`:
   - Add import: `import 'package:tugtog/core/extensions/string_extensions.dart';`
   - Replace lines 1169-1171:
     ```dart
     final String username = _targetUsername.orPlaceholder('Collector');
     final String bio =
         _targetBio.orPlaceholder('Avid music collector and TugTog member.');
     ```
   - Replace lines 1665-1670:
     ```dart
     final String title = (listing?['title'] as String?).orPlaceholder('Physical Media');
     final String artist =
         (listing?['artist'] as String?).orPlaceholder('Various Artists');
     final String? coverUrl = listing?['cover_art_url'] as String?;
     final String mediaType = (listing?['media_type'] as String?).orPlaceholder('CD');
     final String status = (order['status'] as String?).orPlaceholder('pending_payment');
     ```

10. Update `lib/features/explore/presentation/screens/explore_screen.dart`:
    - Add import: `import 'package:tugtog/core/extensions/string_extensions.dart';`
    - Replace line 1759:
      ```dart
      final username = (seller['username'] as String?).orPlaceholder('seller');
      ```

11. Update `lib/features/notifications/presentation/screens/notifications_screen.dart`:
    - Add import: `import 'package:tugtog/core/extensions/string_extensions.dart';`
    - Replace line 410:
      ```dart
      (n['title'] as String?).orPlaceholder('Notification'),
      ```
    - Replace line 425:
      ```dart
      (n['message'] as String?).orPlaceholder(),
      ```

12. Update `lib/shared/widgets/listing_card.dart`:
    - Add import: `import 'package:tugtog/core/extensions/string_extensions.dart';`
    - Replace lines 53-57:
      ```dart
      final title = (listing['title'] as String?).orPlaceholder();
      final artist = (listing['artist'] as String?).orPlaceholder();
      final mediaType = (listing['media_type'] as String?).orPlaceholder('CD');

      String grade = (listing['condition_grade'] as String?).orPlaceholder('VG+');
      ```
    - Replace lines 62-65:
      ```dart
      final profiles = listing['profiles'] as Map?;
      final sellerName = (profiles?['username'] as String?).orPlaceholder('seller');
      ```

13. Update `lib/features/scanner/presentation/widgets/queue_item_card.dart`:
    - Add import: `import 'package:tugtog/core/extensions/string_extensions.dart';`
    - Replace line 65:
      ```dart
      final String fullTitle = (result['title'] as String?).orPlaceholder('Unknown Release');
      ```
    - Replace line 85:
      ```dart
      final String rawCondition = (widget.item['condition'] as String?).orPlaceholder('Grade');
      ```

## Check it

- `dart analyze` exits clean (0 errors, 0 warnings).
- `grep -c "extension StringX on String?" lib/core/extensions/string_extensions.dart` → `1`
- `grep -c "orPlaceholder\|isUsable" lib/features/orders/presentation/widgets/phase_shipped.dart` → `>= 6`
- `grep -c "orPlaceholder" lib/features/orders/presentation/widgets/order_summary_panel.dart` → `2`
- `grep -c "orPlaceholder\|isUsable" lib/features/listings/presentation/screens/item_details_screen.dart` → `8`
- `grep -c "orPlaceholder" lib/features/checkout/presentation/screens/checkout_screen.dart` → `3`
- `grep -c "orPlaceholder" lib/features/chat/presentation/screens/chat_room_screen.dart` → `2`
- `grep -c "orPlaceholder" lib/features/chat/presentation/screens/chat_inbox_screen.dart` → `3`
- `grep -c "orPlaceholder\|isUsable" lib/features/profile/presentation/screens/reviews_screen.dart` → `2`
- `grep -c "orPlaceholder" lib/features/profile/presentation/screens/profile_screen.dart` → `6`
- `grep -c "orPlaceholder" lib/features/explore/presentation/screens/explore_screen.dart` → `1`
- `grep -c "orPlaceholder" lib/features/notifications/presentation/screens/notifications_screen.dart` → `2`
- `grep -c "orPlaceholder" lib/shared/widgets/listing_card.dart` → `5`
- `grep -c "orPlaceholder" lib/features/scanner/presentation/widgets/queue_item_card.dart` → `2`

## Don't touch

- Form controllers (`TextEditingController(text: ... ?? '')` in `edit_profile_screen.dart`, `listing_form_screen.dart`, `price_input_sheet.dart`, `scan_defaults_configurator.dart`) because empty form inputs should stay empty `''`, not `'-'`.
- Exception/error message formatting (`e.toString()`) and internal keys (`Key(n['id'].toString())`) or URL/auth headers.
- Any generated files (`*.g.dart`, `*.freezed.dart`, `*.gen.dart`, `*.mocks.dart`) or files in `test/`.
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that missing, empty, or stringified `"null"` API values across orders, listings, checkout, chat, reviews, profiles, notifications, explore, and the scan queue now flow through one shared `String?` helper so users see clean placeholders or hidden optional fields instead of `"null"` or blank gaps. Point them to an order's shipped tracking screen (or any listing details screen) to see it in action.
