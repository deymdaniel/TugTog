# Fix: Dates and times show raw timestamps or hardcoded English formats instead of the user's locale

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if" happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/format-date-times
- **Needs new dependency**: `intl: ^0.20.3` (already resolved transitively in `pubspec.lock` at `0.20.3`; promote to a direct dependency in `pubspec.yaml` so `package:intl/intl.dart` and `package:intl/date_symbol_data_local.dart` imports satisfy `depend_on_referenced_packages`)

## Why

Order details currently print raw `DateTime.toString()` output (`2026-12-20 14:44`) instead of a readable date, and chat, listings, profiles, and scanner drafts rely on duplicated hand-built month arrays and manual 12-hour clock math hardcoded to English. Users reading timestamps across the app see inconsistent, unlocalized date strings instead of dates formatted with `DateFormat` from `intl` for their locale. Centralizing date formatting in one shared `DateTime?` extension and initializing locale data once at startup fixes all seven display sites consistently.

## Where

Every affected date/time display location found across `lib/` (7 locations in 7 files):

```dart
// lib/features/orders/presentation/widgets/order_summary_panel.dart:165-170 — current
        _buildDetailRow(
          'Date Created',
          DateTime.parse(
            order['created_at'] as String,
          ).toLocal().toString().substring(0, 16),
        ),
```

```dart
// lib/features/chat/presentation/screens/chat_inbox_screen.dart:237-251 — current
  String _formatTimeAgo(DateTime? time) {
    if (time == null) return '';
    final diff = DateTime.now().difference(time);
    if (diff.inDays > 7) {
      return '${time.month}/${time.day}/${time.year}';
    } else if (diff.inDays > 0) {
      return '${diff.inDays}d';
    } else if (diff.inHours > 0) {
      return '${diff.inHours}h';
    } else if (diff.inMinutes > 0) {
      return '${diff.inMinutes}m';
    } else {
      return 'now';
    }
  }
```

```dart
// lib/features/chat/presentation/screens/chat_inbox_screen.dart:563-568 — current caller
                                    if (room.lastMessageAt != null) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatTimeAgo(room.lastMessageAt),
```

```dart
// lib/features/chat/presentation/screens/chat_room_screen.dart:643-650 — current
  String _formatTimestamp(DateTime dt) {
    final local = dt.toLocal();
    final hour = local.hour;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    final formattedHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    return '$formattedHour:$minute $period';
  }
```

```dart
// lib/features/chat/presentation/screens/chat_room_screen.dart:472-474 — current caller
                            child: Text(
                              _formatTimestamp(message.createdAt),
```

```dart
// lib/features/chat/presentation/widgets/chat_offer_bubble.dart:369-376 — current
  String _formatTimestamp(DateTime dt) {
    final local = dt.toLocal();
    final hour = local.hour;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    final formattedHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    return '$formattedHour:$minute $period';
  }
```

```dart
// lib/features/chat/presentation/widgets/chat_offer_bubble.dart:355-357 — current caller
              child: Text(
                _formatTimestamp(widget.message.createdAt),
```

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:1669-1691 — current
  String _formatUploadedDate(String? createdAtStr) {
    if (createdAtStr == null) return 'Unknown Date';
    try {
      final date = DateTime.parse(createdAtStr).toLocal();
      final months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return 'Listed: ${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (_) {
      return 'Unknown Date';
    }
  }
```

```dart
// lib/features/listings/presentation/screens/item_details_screen.dart:788-791 — current caller
                            Text(
                              _formatUploadedDate(
                                _listingData['created_at'] as String?,
                              ),
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:797-816 — current
            if (data['created_at'] != null) {
              final date = DateTime.tryParse(data['created_at'] as String);
              if (date != null) {
                final months = [
                  'Jan',
                  'Feb',
                  'Mar',
                  'Apr',
                  'May',
                  'Jun',
                  'Jul',
                  'Aug',
                  'Sep',
                  'Oct',
                  'Nov',
                  'Dec',
                ];
                _memberSince = '${months[date.month - 1]} ${date.year}';
              }
            }
```

```dart
// lib/features/profile/presentation/screens/profile_screen.dart:109, 155, 1422, 1433 — current state & display
  String? _memberSince;
...
                _memberSince = null;
...
                      if (_memberSince != null) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              LucideIcons.calendar,
                              size: 14,
                              color: isDark ? Colors.white54 : Colors.black54,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Member since $_memberSince',
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:2994-3013 — current
  String _formatTimestamp(DateTime dt) {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final min = dt.minute.toString().padLeft(2, '0');
    return '${months[dt.month - 1]} ${dt.day}, $hour:$min $period';
  }
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:2920-2921 — current caller
                                                Text(
                                                  '$total items • Saved ${updatedAt != null ? _formatTimestamp(updatedAt) : "unknown"}',
```

## The fix

Promote `intl: ^0.20.3` to a direct dependency, call `await initializeDateFormatting();` once in `bootstrap.dart`, and collect every date/time format into a single `DateTimeX` extension on `DateTime?` at `lib/core/utils/date_time_extensions.dart` (alongside the existing utility file `lib/core/utils/device_performance.dart`). Every call site reads `Localizations.localeOf(context).languageCode` and invokes the matching method on `DateTimeX`, replacing raw `.toString().substring(0, 16)`, hand-built month arrays, and manual hour/minute/period formatting.

```dart
// lib/core/utils/date_time_extensions.dart — target
import 'package:intl/intl.dart';

extension DateTimeX on DateTime? {
  // 24 July 2016, 14:44
  String formattedDateTime(String languageCode) {
    if (this == null) return 'N/A';

    return DateFormat('d MMMM yyyy, HH:mm', languageCode).format(this!.toLocal());
  }

  // 24 Jul 2016
  String formattedDate(String languageCode) {
    if (this == null) return 'N/A';

    return DateFormat('d MMM yyyy', languageCode).format(this!.toLocal());
  }

  // Jul 2016 (for "Member since" display)
  String formattedMonthYear(String languageCode) {
    if (this == null) return 'N/A';

    return DateFormat('MMM yyyy', languageCode).format(this!.toLocal());
  }

  // Friday, 24 July
  String formattedWeekdayDate(String languageCode) {
    if (this == null) return 'N/A';

    return DateFormat('EEEE, d MMMM', languageCode).format(this!.toLocal());
  }

  // 14:44
  String get formattedTime {
    if (this == null) return 'N/A';

    return DateFormat('HH:mm').format(this!.toLocal());
  }

  // Today · Yesterday · 24 Jul 2016
  String formattedDayOrDate(String languageCode) {
    if (this == null) return 'N/A';

    if (isToday) return 'Today';
    if (isYesterday) return 'Yesterday';

    return formattedDate(languageCode);
  }

  // 2016-07-24, for requests only
  String get formattedForBackend {
    if (this == null) return '';

    return DateFormat('yyyy-MM-dd').format(this!);
  }

  bool get isToday {
    if (this == null) return false;

    final DateTime local = this!.toLocal();
    final DateTime now = DateTime.now();

    return local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
  }

  bool get isYesterday {
    if (this == null) return false;

    final DateTime local = this!.toLocal();
    final DateTime yesterday = DateTime.now().subtract(
      const Duration(days: 1),
    );

    return local.year == yesterday.year &&
        local.month == yesterday.month &&
        local.day == yesterday.day;
  }
}
```

## Steps

1. **Add `intl` as a direct dependency in `pubspec.yaml`.**
   Under `dependencies:` right after `timeago: ^3.7.1`, add `intl: ^0.20.3`:

   ```yaml
     cached_network_image: ^3.4.1
     intl: ^0.20.3
     timeago: ^3.7.1
   ```

   Then run `flutter pub get`.

2. **Create `lib/core/utils/date_time_extensions.dart`.**
   Create the file with the exact contents shown below:

   ```dart
   import 'package:intl/intl.dart';

   extension DateTimeX on DateTime? {
     // 24 July 2016, 14:44
     String formattedDateTime(String languageCode) {
       if (this == null) return 'N/A';

       return DateFormat(
         'd MMMM yyyy, HH:mm',
         languageCode,
       ).format(this!.toLocal());
     }

     // 24 Jul 2016
     String formattedDate(String languageCode) {
       if (this == null) return 'N/A';

       return DateFormat('d MMM yyyy', languageCode).format(this!.toLocal());
     }

     // Jul 2016 (for "Member since" display)
     String formattedMonthYear(String languageCode) {
       if (this == null) return 'N/A';

       return DateFormat('MMM yyyy', languageCode).format(this!.toLocal());
     }

     // Friday, 24 July
     String formattedWeekdayDate(String languageCode) {
       if (this == null) return 'N/A';

       return DateFormat('EEEE, d MMMM', languageCode).format(this!.toLocal());
     }

     // 14:44
     String get formattedTime {
       if (this == null) return 'N/A';

       return DateFormat('HH:mm').format(this!.toLocal());
     }

     // Today · Yesterday · 24 Jul 2016
     String formattedDayOrDate(String languageCode) {
       if (this == null) return 'N/A';

       if (isToday) return 'Today';
       if (isYesterday) return 'Yesterday';

       return formattedDate(languageCode);
     }

     // 2016-07-24, for requests only
     String get formattedForBackend {
       if (this == null) return '';

       return DateFormat('yyyy-MM-dd').format(this!);
     }

     bool get isToday {
       if (this == null) return false;

       final DateTime local = this!.toLocal();
       final DateTime now = DateTime.now();

       return local.year == now.year &&
           local.month == now.month &&
           local.day == now.day;
     }

     bool get isYesterday {
       if (this == null) return false;

       final DateTime local = this!.toLocal();
       final DateTime yesterday = DateTime.now().subtract(
         const Duration(days: 1),
       );

       return local.year == yesterday.year &&
           local.month == yesterday.month &&
           local.day == yesterday.day;
     }
   }
   ```

3. **Initialize date formatting locale data once in `lib/app/bootstrap.dart`.**
   - Add import after line 9 (`import 'package:hive_flutter/hive_flutter.dart';`):
     ```dart
     import 'package:intl/date_symbol_data_local.dart';
     ```
   - Inside `_bootstrapServicesAndRun`, right after `await Hive.initFlutter();` (line 86), add:
     ```dart
       // Initialize intl date formatting symbols for user locales
       await initializeDateFormatting();
     ```

4. **Update `lib/features/orders/presentation/widgets/order_summary_panel.dart`.**
   - Add import after `import 'package:tugtog/core/theme/app_colors.dart';` (line 5):
     ```dart
     import 'package:tugtog/core/utils/date_time_extensions.dart';
     ```
   - Replace lines 165-170:
     ```dart
             _buildDetailRow(
               'Date Created',
               DateTime.parse(
                 order['created_at'] as String,
               ).toLocal().toString().substring(0, 16),
             ),
     ```
     with:
     ```dart
             _buildDetailRow(
               'Date Created',
               DateTime.tryParse(
                 order['created_at'] as String? ?? '',
               ).formattedDateTime(Localizations.localeOf(context).languageCode),
             ),
     ```

5. **Update `lib/features/chat/presentation/screens/chat_inbox_screen.dart`.**
   - Add import after `import 'package:tugtog/core/theme/app_colors.dart';` (line 10):
     ```dart
     import 'package:tugtog/core/utils/date_time_extensions.dart';
     ```
   - Replace lines 237-251:
     ```dart
       String _formatTimeAgo(DateTime? time) {
         if (time == null) return '';
         final diff = DateTime.now().difference(time);
         if (diff.inDays > 7) {
           return '${time.month}/${time.day}/${time.year}';
         } else if (diff.inDays > 0) {
           return '${diff.inDays}d';
         } else if (diff.inHours > 0) {
           return '${diff.inHours}h';
         } else if (diff.inMinutes > 0) {
           return '${diff.inMinutes}m';
         } else {
           return 'now';
         }
       }
     ```
     with:
     ```dart
       String _formatTimeAgo(DateTime? time, String languageCode) {
         if (time == null) return '';
         final diff = DateTime.now().difference(time);
         if (diff.inDays > 7) {
           return time.formattedDate(languageCode);
         } else if (diff.inDays > 0) {
           return '${diff.inDays}d';
         } else if (diff.inHours > 0) {
           return '${diff.inHours}h';
         } else if (diff.inMinutes > 0) {
           return '${diff.inMinutes}m';
         } else {
           return 'now';
         }
       }
     ```
   - Replace line 566:
     ```dart
                                             _formatTimeAgo(room.lastMessageAt),
     ```
     with:
     ```dart
                                             _formatTimeAgo(
                                               room.lastMessageAt,
                                               Localizations.localeOf(
                                                 context,
                                               ).languageCode,
                                             ),
     ```

6. **Update `lib/features/chat/presentation/screens/chat_room_screen.dart`.**
   - Add import after `import 'package:tugtog/core/theme/app_colors.dart';` (line 16):
     ```dart
     import 'package:tugtog/core/utils/date_time_extensions.dart';
     ```
   - Replace line 473:
     ```dart
                                   _formatTimestamp(message.createdAt),
     ```
     with:
     ```dart
                                   message.createdAt.formattedTime,
     ```
   - Delete lines 643-650:
     ```dart
       String _formatTimestamp(DateTime dt) {
         final local = dt.toLocal();
         final hour = local.hour;
         final minute = local.minute.toString().padLeft(2, '0');
         final period = hour >= 12 ? 'PM' : 'AM';
         final formattedHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
         return '$formattedHour:$minute $period';
       }
     ```

7. **Update `lib/features/chat/presentation/widgets/chat_offer_bubble.dart`.**
   - Add import after `import 'package:tugtog/core/theme/app_colors.dart';` (line 11):
     ```dart
     import 'package:tugtog/core/utils/date_time_extensions.dart';
     ```
   - Replace line 356:
     ```dart
                     _formatTimestamp(widget.message.createdAt),
     ```
     with:
     ```dart
                     widget.message.createdAt.formattedTime,
     ```
   - Delete lines 369-376:
     ```dart
       String _formatTimestamp(DateTime dt) {
         final local = dt.toLocal();
         final hour = local.hour;
         final minute = local.minute.toString().padLeft(2, '0');
         final period = hour >= 12 ? 'PM' : 'AM';
         final formattedHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
         return '$formattedHour:$minute $period';
       }
     ```

8. **Update `lib/features/listings/presentation/screens/item_details_screen.dart`.**
   - Add import after `import 'package:tugtog/core/theme/app_colors.dart';` (line 7):
     ```dart
     import 'package:tugtog/core/utils/date_time_extensions.dart';
     ```
   - Replace lines 788-791:
     ```dart
                                 Text(
                                   _formatUploadedDate(
                                     _listingData['created_at'] as String?,
                                   ),
     ```
     with:
     ```dart
                                 Text(
                                   _formatUploadedDate(
                                     _listingData['created_at'] as String?,
                                     Localizations.localeOf(
                                       context,
                                     ).languageCode,
                                   ),
     ```
   - Replace lines 1669-1691:
     ```dart
       String _formatUploadedDate(String? createdAtStr) {
         if (createdAtStr == null) return 'Unknown Date';
         try {
           final date = DateTime.parse(createdAtStr).toLocal();
           final months = [
             'Jan',
             'Feb',
             'Mar',
             'Apr',
             'May',
             'Jun',
             'Jul',
             'Aug',
             'Sep',
             'Oct',
             'Nov',
             'Dec',
           ];
           return 'Listed: ${months[date.month - 1]} ${date.day}, ${date.year}';
         } catch (_) {
           return 'Unknown Date';
         }
       }
     ```
     with:
     ```dart
       String _formatUploadedDate(String? createdAtStr, String languageCode) {
         if (createdAtStr == null) return 'Unknown Date';
         final date = DateTime.tryParse(createdAtStr);
         if (date == null) return 'Unknown Date';
         return 'Listed: ${date.formattedDate(languageCode)}';
       }
     ```

9. **Update `lib/features/profile/presentation/screens/profile_screen.dart`.**
   Store the parsed `DateTime?` instead of a pre-formatted string so `build` can format it with `Localizations.localeOf(context).languageCode` without crossing an async gap.
   - Add import after `import 'package:tugtog/core/theme/app_colors.dart';` (line 10):
     ```dart
     import 'package:tugtog/core/utils/date_time_extensions.dart';
     ```
   - Replace line 109:
     ```dart
       String? _memberSince;
     ```
     with:
     ```dart
       DateTime? _memberSinceDate;
     ```
   - Replace line 155:
     ```dart
                     _memberSince = null;
     ```
     with:
     ```dart
                     _memberSinceDate = null;
     ```
   - Replace lines 797-816:
     ```dart
                 if (data['created_at'] != null) {
                   final date = DateTime.tryParse(data['created_at'] as String);
                   if (date != null) {
                     final months = [
                       'Jan',
                       'Feb',
                       'Mar',
                       'Apr',
                       'May',
                       'Jun',
                       'Jul',
                       'Aug',
                       'Sep',
                       'Oct',
                       'Nov',
                       'Dec',
                     ];
                     _memberSince = '${months[date.month - 1]} ${date.year}';
                   }
                 }
     ```
     with:
     ```dart
                 if (data['created_at'] != null) {
                   _memberSinceDate = DateTime.tryParse(
                     data['created_at'] as String,
                   );
                 }
     ```
   - Replace line 1422:
     ```dart
                           if (_memberSince != null) ...[
     ```
     with:
     ```dart
                           if (_memberSinceDate != null) ...[
     ```
   - Replace line 1433:
     ```dart
                                   'Member since $_memberSince',
     ```
     with:
     ```dart
                                   'Member since ${_memberSinceDate.formattedMonthYear(Localizations.localeOf(context).languageCode)}',
     ```

10. **Update `lib/features/scanner/presentation/screens/scan_listing_screen.dart`.**
    - Add import after `import 'package:tugtog/core/theme/app_colors.dart';` (line 16):
      ```dart
      import 'package:tugtog/core/utils/date_time_extensions.dart';
      ```
    - Replace line 2921:
      ```dart
                                                        '$total items • Saved ${updatedAt != null ? _formatTimestamp(updatedAt) : "unknown"}',
      ```
      with:
      ```dart
                                                        '$total items • Saved ${updatedAt != null ? updatedAt.formattedDateTime(Localizations.localeOf(context).languageCode) : "unknown"}',
      ```
    - Delete lines 2994-3013:
      ```dart
        String _formatTimestamp(DateTime dt) {
          final months = [
            'Jan',
            'Feb',
            'Mar',
            'Apr',
            'May',
            'Jun',
            'Jul',
            'Aug',
            'Sep',
            'Oct',
            'Nov',
            'Dec',
          ];
          final period = dt.hour >= 12 ? 'PM' : 'AM';
          final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
          final min = dt.minute.toString().padLeft(2, '0');
          return '${months[dt.month - 1]} ${dt.day}, $hour:$min $period';
        }
      ```

## Check it

Run `dart analyze` and verify it exits clean. Then run these file-scoped checks (each must print the expected count):

- `grep -c "intl: \^0.20.3" pubspec.yaml` -> `1`
- `grep -c "initializeDateFormatting();" lib/app/bootstrap.dart` -> `1`
- `grep -c "extension DateTimeX on DateTime?" lib/core/utils/date_time_extensions.dart` -> `1`
- `grep -c "toString().substring(0, 16)" lib/features/orders/presentation/widgets/order_summary_panel.dart` -> `0`
- `grep -c "formattedDateTime(" lib/features/orders/presentation/widgets/order_summary_panel.dart` -> `1`
- `grep -c "time.month" lib/features/chat/presentation/screens/chat_inbox_screen.dart` -> `0`
- `grep -c "formattedDate(" lib/features/chat/presentation/screens/chat_inbox_screen.dart` -> `1`
- `grep -c "_formatTimestamp" lib/features/chat/presentation/screens/chat_room_screen.dart` -> `0`
- `grep -c "formattedTime" lib/features/chat/presentation/screens/chat_room_screen.dart` -> `1`
- `grep -c "_formatTimestamp" lib/features/chat/presentation/widgets/chat_offer_bubble.dart` -> `0`
- `grep -c "formattedTime" lib/features/chat/presentation/widgets/chat_offer_bubble.dart` -> `1`
- `grep -c "final months = \[" lib/features/listings/presentation/screens/item_details_screen.dart` -> `0`
- `grep -c "formattedDate(" lib/features/listings/presentation/screens/item_details_screen.dart` -> `1`
- `grep -c "final months = \[" lib/features/profile/presentation/screens/profile_screen.dart` -> `0`
- `grep -c "formattedMonthYear(" lib/features/profile/presentation/screens/profile_screen.dart` -> `1`
- `grep -c "final months = \[" lib/features/scanner/presentation/screens/scan_listing_screen.dart` -> `0`
- `grep -c "formattedDateTime(" lib/features/scanner/presentation/screens/scan_listing_screen.dart` -> `1`

## Don't touch

- `lib/features/notifications/presentation/screens/notifications_screen.dart` — uses `timeago.format(...)` for relative timestamps, not raw `DateTime` or hand-built month arrays.
- `lib/features/profile/presentation/screens/reviews_screen.dart` — uses `timeago.format(...)` for relative timestamps.
- `lib/shared/widgets/listing_card.dart` — computes relative listing age (`mo ago`), not a calendar date.
- `lib/features/orders/presentation/widgets/phase_delivered.dart` and `lib/features/orders/presentation/widgets/phase_pending_payment.dart` — render live countdown durations (`HH:MM` / `MM:SS`), not calendar dates.
- `lib/app/app.dart` — do not add `localizationsDelegates` or change `MaterialApp` configuration here.
- `lib/core/services/supabase_service.dart`, `lib/features/explore/domain/saved_search.dart`, and `lib/features/orders/presentation/widgets/dispute_bottom_sheet.dart` — `.toIso8601String()` calls are backend payloads, not user-facing text.
- No new dependencies beyond `intl: ^0.20.3` declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that every date and time shown in the app now formats cleanly for the user's locale through a shared `DateTime?` extension initialized at startup, replacing raw timestamps, hardcoded English month names, and duplicated clock math. Suggest opening an order details screen to see the readable "Date Created" value instead of a raw timestamp.
