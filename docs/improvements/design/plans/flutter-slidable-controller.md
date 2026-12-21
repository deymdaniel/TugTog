# Fix: Swipe-to-delete rows give no visual hint that swiping left reveals an action

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/flutter-slidable-controller
- **Needs new dependency**: `flutter_slidable` (provides `Slidable`, `ActionPane`, `DrawerMotion`, `SlidableAction`, and `SlidableController` with `openEndActionPane` / `close` to programmatically peek and close swipe actions). Do **not** add `once` — `hive_flutter` is already in `pubspec.yaml` and initialized in `lib/app/bootstrap.dart`.

## Why

Users who do not already expect hidden actions behind list rows never discover that notifications and queued scan items can be swiped left to delete. By switching both rows to `Slidable` and programmatically peeking and closing the action pane once on the first item (`index == 0`), TugTog teaches the gesture the very first time a user sees each list. The hint is persisted locally with Hive so it plays only once per device per list.

## Where

Every swipe-action list row in `lib/` (excluding `*.g.dart`, `*.freezed.dart`, `*.gen.dart`, `*.mocks.dart`, and `test/`):

1. `lib/features/notifications/presentation/screens/notifications_screen.dart:317` (called from `ListView.separated` at line 220):

```dart
// lib/features/notifications/presentation/screens/notifications_screen.dart:207-223 — current
              child: ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: _notifications.length + (_isLoadingMore ? 1 : 0),
                separatorBuilder: (context, index) => const SizedBox(height: 0),
                itemBuilder: (context, index) {
                  if (index == _notifications.length) {
                    return const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final n = _notifications[index];
                  return _buildNotificationCard(n, isDark);
                },
              ),
```

```dart
// lib/features/notifications/presentation/screens/notifications_screen.dart:317-343 — current
    return Dismissible(
      key: Key(n['id'].toString()),
      direction: DismissDirection.endToStart,
      background: Container(
        color: const Color(0xFFEF4444), // Tailwind Red 500
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20.0),
        child: const Icon(LucideIcons.trash, color: Colors.white),
      ),
      onDismissed: (direction) async {
        setState(() {
          _notifications.removeWhere((item) => item['id'] == n['id']);
        });
        try {
          await SupabaseService.instance.client
              .from('in_app_notifications')
              .delete()
              .eq('id', n['id'] as Object);
        } catch (e, st) {
          AppLogger.error(
            'Error dismissing notification',
            error: e,
            stackTrace: st,
          );
        }
      },
      child: InteractiveCard(
```

2. `lib/features/scanner/presentation/widgets/queue_item_card.dart:494` (called from `SliverList.builder` in `lib/features/scanner/presentation/screens/scan_listing_screen.dart:1919`):

```dart
// lib/features/scanner/presentation/widgets/queue_item_card.dart:46-48 — current
class _QueueItemCardState extends State<QueueItemCard> {
  double _dismissProgress = 0.0;
  bool _dismissThresholdReached = false;
```

```dart
// lib/features/scanner/presentation/widgets/queue_item_card.dart:492-556 — current
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Dismissible(
        key: Key(widget.item['id']?.toString() ?? UniqueKey().toString()),
        direction: DismissDirection.endToStart,
        background: const SizedBox.shrink(),
        onUpdate: (details) {
          if (details.reached != _dismissThresholdReached) {
            setState(() {
              _dismissThresholdReached = details.reached;
            });
            if (details.reached) {
              HapticFeedback.mediumImpact();
            } else {
              HapticFeedback.lightImpact();
            }
          }
          setState(() {
            _dismissProgress = details.progress;
          });
        },
        secondaryBackground: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.redAccent.withValues(alpha: 0.4),
                Colors.redAccent.withValues(alpha: 0.95),
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.redAccent.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: AnimatedScale(
            scale: _dismissThresholdReached ? 1.25 : 1.0,
            duration: const Duration(milliseconds: 150),
            child: AnimatedRotation(
              turns: _dismissThresholdReached ? -0.05 : 0.0,
              duration: const Duration(milliseconds: 150),
              child: Icon(
                LucideIcons.trash2,
                color: _dismissThresholdReached
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.7),
                size: 24,
              ),
            ),
          ),
        ),
        onDismissed: (_) {
          widget.onDelete();
        },
        child: Opacity(
          opacity: (1.0 - _dismissProgress).clamp(0.1, 1.0),
          child: cardWidget,
        ),
      ),
    );
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:1919-1928 — current
                              return QueueItemCard(
                                key: Key(
                                  item['id']?.toString() ??
                                      UniqueKey().toString(),
                                ),
                                item: item,
                                isSelected: _selectedIndexes.contains(index),
                                isSelectionMode: _selectedIndexes.isNotEmpty,
                                isInvalid: isInvalid,
                                isPro: _isPro,
```

## The fix

Replace each `Dismissible` with `Slidable` controlled by a `SlidableController(this)` (using `SingleTickerProviderStateMixin`). On the first item (`isFirst: index == 0`), check a Hive box named `'ui_hints'`; if the hint key has not been recorded yet, mark it shown and run the exact article preview timings:

1. Wait `const Duration(milliseconds: 500)` for the page to finish settling; `if (!mounted) return;`
2. Call `await _controller.openEndActionPane(duration: const Duration(milliseconds: 400));`
3. Wait `const Duration(milliseconds: 900)`; `if (!mounted) return;`
4. Call `await _controller.close(duration: const Duration(milliseconds: 300));`

Both TugTog lists only have a swipe-left (`endToStart`) delete action — neither has a swipe-right action — so only `endActionPane` is configured and previewed (do not add a fake `startActionPane`).

Target pattern (shown for reference; exact drop-in code for each file is in **Steps**):

```dart
// target pattern
class _SwipeableRow extends StatefulWidget {
  final bool isFirst;
  final VoidCallback onDelete;
  final Widget child;
  const _SwipeableRow({
    super.key,
    required this.isFirst,
    required this.onDelete,
    required this.child,
  });

  @override
  State<_SwipeableRow> createState() => _SwipeableRowState();
}

class _SwipeableRowState extends State<_SwipeableRow>
    with SingleTickerProviderStateMixin {
  late final SlidableController _controller;

  @override
  void initState() {
    super.initState();
    _controller = SlidableController(this);
    if (widget.isFirst) {
      _maybeRunPreview();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _maybeRunPreview() async {
    final box = Hive.isBoxOpen('ui_hints')
        ? Hive.box<bool>('ui_hints')
        : await Hive.openBox<bool>('ui_hints');
    if (box.get('swipe_hint_key', defaultValue: false) == true) return;
    await box.put('swipe_hint_key', true);
    await _runPreview();
  }

  Future<void> _runPreview() async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    await _controller.openEndActionPane(
      duration: const Duration(milliseconds: 400),
    );
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    await _controller.close(duration: const Duration(milliseconds: 300));
  }

  @override
  Widget build(BuildContext context) {
    return Slidable(
      controller: _controller,
      endActionPane: ActionPane(
        extentRatio: 0.2,
        motion: const DrawerMotion(),
        children: [
          SlidableAction(
            onPressed: (_) => widget.onDelete(),
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
            icon: LucideIcons.trash,
          ),
        ],
      ),
      child: widget.child,
    );
  }
}
```

## Steps

1. **Add `flutter_slidable` to `pubspec.yaml`** under `dependencies:` (run `flutter pub add flutter_slidable` or add the latest compatible version and run `flutter pub get`). Do not add `once`.

2. **Update `lib/features/notifications/presentation/screens/notifications_screen.dart`**:
   - Add imports at the top of the file:
     ```dart
     import 'package:flutter_slidable/flutter_slidable.dart';
     import 'package:hive_flutter/hive_flutter.dart';
     ```
   - In `build`, update line 220 to pass `isFirst: index == 0`:
     ```dart
                       final n = _notifications[index];
                       return _buildNotificationCard(
                         n,
                         isDark,
                         isFirst: index == 0,
                       );
     ```
   - Update `_buildNotificationCard` signature from:
     ```dart
       Widget _buildNotificationCard(Map<String, dynamic> n, bool isDark) {
     ```
     to:
     ```dart
       Widget _buildNotificationCard(
         Map<String, dynamic> n,
         bool isDark, {
         required bool isFirst,
       }) {
     ```
   - Replace the `Dismissible(...)` wrapper inside `_buildNotificationCard` (lines 317–343, keeping the existing `InteractiveCard(...)` child verbatim) with `_NotificationSlidableItem`:
     ```dart
         return _NotificationSlidableItem(
           key: Key(n['id'].toString()),
           isFirst: isFirst,
           onDelete: () async {
             setState(() {
               _notifications.removeWhere((item) => item['id'] == n['id']);
             });
             try {
               await SupabaseService.instance.client
                   .from('in_app_notifications')
                   .delete()
                   .eq('id', n['id'] as Object);
             } catch (e, st) {
               AppLogger.error(
                 'Error dismissing notification',
                 error: e,
                 stackTrace: st,
               );
             }
           },
           child: InteractiveCard(
     ```
   - Add the private `_NotificationSlidableItem` widget at the bottom of `lib/features/notifications/presentation/screens/notifications_screen.dart` (after the closing brace of `_NotificationsScreenState`):
     ```dart
     class _NotificationSlidableItem extends StatefulWidget {
       final bool isFirst;
       final VoidCallback onDelete;
       final Widget child;

       const _NotificationSlidableItem({
         super.key,
         required this.isFirst,
         required this.onDelete,
         required this.child,
       });

       @override
       State<_NotificationSlidableItem> createState() =>
           _NotificationSlidableItemState();
     }

     class _NotificationSlidableItemState extends State<_NotificationSlidableItem>
         with SingleTickerProviderStateMixin {
       late final SlidableController _controller;

       @override
       void initState() {
         super.initState();
         _controller = SlidableController(this);
         if (widget.isFirst) {
           _maybeRunPreview();
         }
       }

       @override
       void dispose() {
         _controller.dispose();
         super.dispose();
       }

       Future<void> _maybeRunPreview() async {
         final box = Hive.isBoxOpen('ui_hints')
             ? Hive.box<bool>('ui_hints')
             : await Hive.openBox<bool>('ui_hints');
         if (box.get('notifications_swipe_hint', defaultValue: false) == true) {
           return;
         }
         await box.put('notifications_swipe_hint', true);
         await _runPreview();
       }

       Future<void> _runPreview() async {
         await Future.delayed(const Duration(milliseconds: 500));
         if (!mounted) return;
         await _controller.openEndActionPane(
           duration: const Duration(milliseconds: 400),
         );
         await Future.delayed(const Duration(milliseconds: 900));
         if (!mounted) return;
         await _controller.close(duration: const Duration(milliseconds: 300));
       }

       @override
       Widget build(BuildContext context) {
         return Slidable(
           controller: _controller,
           endActionPane: ActionPane(
             extentRatio: 0.2,
             motion: const DrawerMotion(),
             children: [
               SlidableAction(
                 onPressed: (_) => widget.onDelete(),
                 backgroundColor: AppColors.error,
                 foregroundColor: Colors.white,
                 icon: LucideIcons.trash,
               ),
             ],
           ),
           child: widget.child,
         );
       }
     }
     ```

3. **Update `lib/features/scanner/presentation/widgets/queue_item_card.dart`**:
   - Add imports at the top of the file:
     ```dart
     import 'package:flutter_slidable/flutter_slidable.dart';
     import 'package:hive_flutter/hive_flutter.dart';
     ```
   - Add `final bool isFirst;` to `QueueItemCard` (defaulting to `false` so any caller omitting it still compiles):
     ```dart
       final bool isFirst;
     ```
     and in the constructor:
     ```dart
         this.isFirst = false,
     ```
   - Replace `_QueueItemCardState` header (lines 46–48) with:
     ```dart
     class _QueueItemCardState extends State<QueueItemCard>
         with SingleTickerProviderStateMixin {
       late final SlidableController _controller;

       @override
       void initState() {
         super.initState();
         _controller = SlidableController(this);
         if (widget.isFirst && !widget.isSelectionMode) {
           _maybeRunPreview();
         }
       }

       @override
       void dispose() {
         _controller.dispose();
         super.dispose();
       }

       Future<void> _maybeRunPreview() async {
         final box = Hive.isBoxOpen('ui_hints')
             ? Hive.box<bool>('ui_hints')
             : await Hive.openBox<bool>('ui_hints');
         if (box.get('queue_item_swipe_hint', defaultValue: false) == true) {
           return;
         }
         await box.put('queue_item_swipe_hint', true);
         await _runPreview();
       }

       Future<void> _runPreview() async {
         await Future.delayed(const Duration(milliseconds: 500));
         if (!mounted) return;
         await _controller.openEndActionPane(
           duration: const Duration(milliseconds: 400),
         );
         await Future.delayed(const Duration(milliseconds: 900));
         if (!mounted) return;
         await _controller.close(duration: const Duration(milliseconds: 300));
       }
     ```
   - In `cardWidget`'s `BoxDecoration` (lines 115–124), replace the `_dismissProgress`-driven `borderRadius` with:
     ```dart
               borderRadius: BorderRadius.circular(16),
     ```
   - Keep the selection-mode early return (`if (widget.isSelectionMode)`) untouched.
   - Replace the `Dismissible(...)` return block (lines 492–555) with:
     ```dart
         return Padding(
           padding: const EdgeInsets.only(bottom: 12),
           child: Slidable(
             controller: _controller,
             endActionPane: ActionPane(
               extentRatio: 0.2,
               motion: const DrawerMotion(),
               children: [
                 SlidableAction(
                   onPressed: (_) {
                     HapticFeedback.mediumImpact();
                     widget.onDelete();
                   },
                   backgroundColor: Colors.redAccent,
                   foregroundColor: Colors.white,
                   icon: LucideIcons.trash2,
                   borderRadius: BorderRadius.circular(16),
                 ),
               ],
             ),
             child: cardWidget,
           ),
         );
     ```

4. **Update `lib/features/scanner/presentation/screens/scan_listing_screen.dart`**:
   - At line 1919 inside `SliverList.builder`, pass `isFirst: index == 0` to `QueueItemCard`:
     ```dart
                                   return QueueItemCard(
                                     key: Key(
                                       item['id']?.toString() ??
                                           UniqueKey().toString(),
                                     ),
                                     item: item,
                                     isFirst: index == 0,
                                     isSelected: _selectedIndexes.contains(index),
                                     isSelectionMode: _selectedIndexes.isNotEmpty,
                                     isInvalid: isInvalid,
                                     isPro: _isPro,
     ```

## Check it

- `dart analyze` exits clean.
- `grep -c "Dismissible" lib/features/notifications/presentation/screens/notifications_screen.dart` → `0`
- `grep -c "openEndActionPane" lib/features/notifications/presentation/screens/notifications_screen.dart` → `1`
- `grep -c "notifications_swipe_hint" lib/features/notifications/presentation/screens/notifications_screen.dart` → `2`
- `grep -c "Dismissible" lib/features/scanner/presentation/widgets/queue_item_card.dart` → `0`
- `grep -c "openEndActionPane" lib/features/scanner/presentation/widgets/queue_item_card.dart` → `1`
- `grep -c "queue_item_swipe_hint" lib/features/scanner/presentation/widgets/queue_item_card.dart` → `2`
- `grep -c "isFirst: index == 0" lib/features/scanner/presentation/screens/scan_listing_screen.dart` → `1`

## Don't touch

- `lib/features/checkout/presentation/screens/checkout_screen.dart:241` — `barrierDismissible: false` on a dialog, not a swipeable list row.
- `lib/features/listings/presentation/screens/item_details_screen.dart:362,1243` — `barrierDismissible: false` on dialogs, not swipeable list rows.
- `lib/features/profile/presentation/screens/profile_screen.dart:1905` and `lib/shared/widgets/media_type_selector.dart:52` — horizontal drag segmented selectors, not swipe-action list items.
- `lib/app/bootstrap.dart` — `Hive.initFlutter()` is already called at startup; do not add new startup initialization.
- No new dependencies other than `flutter_slidable` declared in the header (do not add `once`).
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that the first notification row and the first queued scan item now briefly slide open to show the red delete button and close again on a user's first visit to each list, remembering that they've seen it so it only plays once. Open the Notifications screen (with at least one notification) on a fresh install to see it in action.
