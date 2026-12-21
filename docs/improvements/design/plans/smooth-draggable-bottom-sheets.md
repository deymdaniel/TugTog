# Fix: Bottom sheets feel stiff and don't follow your finger smoothly

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/smooth-draggable-bottom-sheets
- **Needs new dependency**: none

## Why

Material's default `showModalBottomSheet` opens and closes with a fixed, mechanical curve that doesn't carry the speed of a user's fling or settle like a spring. Replacing it on TugTog's small, non-scrolling modals (photo picker, price entry, condition grade pickers, settings info sheets, and the dispute sheet) makes them track the user's finger directly, resist overdragging, and snap open or closed with smooth spring physics.

Full-screen and scrollable sheets are intentionally out of scope because an inner scrollable steals vertical drag gestures and prevents drag-to-dismiss; those 7 call sites are listed under **Don't touch**.

## Where

Every small, non-scrolling `showModalBottomSheet` call site across `lib/` (7 locations in 4 files):

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:224-242 — current
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photos (Continuous)'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
          ],
        ),
      ),
    );
```

```dart
// lib/features/orders/presentation/widgets/phase_delivered.dart:222-228 — current
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (context) =>
                    DisputeBottomSheet(orderId: widget.order['id'] as String),
              );
```

```dart
// lib/features/profile/presentation/screens/settings_screen.dart:63-144 — current
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color:
                          (isDark ? AppColors.darkPrimary : AppColors.primary)
                              .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                body,
                style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                  height: 1.5,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 24),
              if (actionLabel != null && onAction != null) ...[
                BouncingButton(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    onAction();
                  },
                  child: Text(actionLabel),
                ),
                const SizedBox(height: 8),
              ],
              TextButton(
                onPressed: () => Navigator.pop(sheetContext),
                style: TextButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                ),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:593-602 — current
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => PriceInputSheet(
        title: 'Set Price',
        submitLabel: 'SAVE PRICE',
        initialValue: initialPrice,
      ),
    ).then((value) {
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:629-696 — current
    showModalBottomSheet<dynamic>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF18181B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Set Condition',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: grades.map((grade) {
                    final isSelected = grade == initialCondition;
                    return InkWell(
                      onTap: () {
                        Navigator.pop(context, grade);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary
                              : (isDark
                                    ? Colors.white.withValues(alpha: 0.05)
                                    : Colors.black.withValues(alpha: 0.03)),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          grade,
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : (isDark ? Colors.white70 : Colors.black87),
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    ).then((value) {
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:730-738 — current
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => PriceInputSheet(
        title: 'Set Price for Selected',
        submitLabel: 'APPLY TO ${_selectedIndexes.length} ITEMS',
      ),
    ).then((value) {
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:764-824 — current
    showModalBottomSheet<dynamic>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF18181B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Set Condition for Selected',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: grades.map((grade) {
                    return InkWell(
                      onTap: () {
                        Navigator.pop(context, grade);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.black.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          grade,
                          style: TextStyle(
                            color: isDark ? Colors.white70 : Colors.black87,
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    ).then((value) {
```

Supporting widget whose redundant surface wrapper is removed so `SheetContainer` owns the corners and fill:

```dart
// lib/features/scanner/presentation/widgets/price_input_sheet.dart:39-50 — current
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 24,
        right: 24,
        top: 24,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF18181B) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
```

## The fix

Add `lib/shared/widgets/spring_bottom_sheet.dart` with the article's `showSpringBottomSheet`, `SpringSheetRoute`, `SheetContainer`, and `_ClampedAnimation`:

- Uses `AnimationController.unbounded` with critically damped springs:
  - Enter: `SpringDescription(mass: 1, stiffness: 438.6, damping: 41.9)` (300ms)
  - Exit: `SpringDescription(mass: 1, stiffness: 987.0, damping: 62.8)` (200ms)
- Overdrag resistance past fully open: `_overdragResistance = 100`
- Dismiss thresholds: `_closeVelocity = 0.9` (sheet heights/sec) or `_closePosition = 0.5`
- Modal barrier color: `const Color(0x8A000000)` driven by `_ClampedAnimation` (`0.0..1.0`)
- Explicit type syntax (`MaterialType.transparency`, `BorderRadius.vertical(top: Radius.circular(20))`) to match TugTog's codebase style
- `SheetContainer` adapted to TugTog's theme tokens (`AppColors.darkSurface` in dark mode, `AppColors.surface` in light mode, top radius `20.0` matching `AppTheme.borderRadius`)
- Optional `useSheetContainer` parameter (default `true`) so `DisputeBottomSheet`—which already renders a translucent `BackdropFilter` glass surface—keeps its blur and border instead of being wrapped in an opaque `ColoredBox`, while still receiving a transparent `Material` ancestor and the exact spring/drag physics.

## Steps

### 1. Create `lib/shared/widgets/spring_bottom_sheet.dart`

Create the new file `/Users/danielbiacan/Desktop/TugTog/lib/shared/widgets/spring_bottom_sheet.dart` with this exact content:

```dart
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:tugtog/core/theme/app_colors.dart';

/// Shows a modal sheet anchored to the bottom edge of the screen.
///
/// A spring-driven replacement for showModalBottomSheet. The sheet enters
/// and exits on smooth springs, and dragging it drives the route animation
/// directly, so the velocity of a released fling is carried into the open
/// or close spring.
///
/// The sheet surface comes from [SheetContainer] when [useSheetContainer] is
/// true; the widget returned by [builder] brings only its content and padding.
/// Pass `useSheetContainer: false` only for sheets that render their own
/// translucent [BackdropFilter] surface.
///
/// Returns a [Future] that resolves to the value passed to [Navigator.pop]
/// when the sheet is closed.
Future<T?> showSpringBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool useSheetContainer = true,
}) {
  return Navigator.of(context).push(
    SpringSheetRoute<T>(
      builder: builder,
      useSheetContainer: useSheetContainer,
    ),
  );
}

/// A route that shows a spring-driven modal sheet at the bottom of the
/// screen.
class SpringSheetRoute<T> extends PopupRoute<T> {
  SpringSheetRoute({
    required this.builder,
    this.useSheetContainer = true,
    super.settings,
  });

  /// Builds the content of the sheet.
  final WidgetBuilder builder;

  /// Whether to wrap the content in [SheetContainer].
  final bool useSheetContainer;

  // SwiftUI's .smooth spring written out as plain numbers: critically
  // damped, stiffness 4pi^2 / duration^2, at 300ms in and 200ms out.
  static const SpringDescription _enterSpring = SpringDescription(
    mass: 1,
    stiffness: 438.6,
    damping: 41.9,
  );
  static const SpringDescription _exitSpring = SpringDescription(
    mass: 1,
    stiffness: 987.0,
    damping: 62.8,
  );

  // Resistance applied when dragging past fully open.
  static const double _overdragResistance = 100;

  // Thresholds past which a released drag closes the sheet: fling speed in
  // sheet heights per second, or resting position as a fraction of height.
  static const double _closeVelocity = 0.9;
  static const double _closePosition = 0.5;

  // Release velocity in sheet heights per second (positive is downward),
  // carried from the drag into the close simulation.
  double? _releaseVelocity;

  bool _popped = false;

  @override
  Color? get barrierColor => const Color(0x8A000000);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 200);

  // The scrim fades with the clamped animation so that dragging past fully
  // open does not push the barrier curve out of range. The slide reads the
  // raw controller.
  @override
  Animation<double>? get animation {
    final Animation<double>? raw = super.animation;
    if (raw == null) return null;

    return _ClampedAnimation(raw);
  }

  @override
  AnimationController createAnimationController() {
    return AnimationController.unbounded(
      duration: transitionDuration,
      reverseDuration: reverseTransitionDuration,
      vsync: navigator!,
    );
  }

  @override
  Simulation? createSimulation({required bool forward}) {
    final double velocity = _releaseVelocity ?? 0;
    _releaseVelocity = null;

    return SpringSimulation(
      forward ? _enterSpring : _exitSpring,
      controller?.value ?? 0,
      forward ? 1 : 0,
      -velocity,
      snapToEnd: true,
    );
  }

  @override
  bool didPop(T? result) {
    _popped = true;

    return super.didPop(result);
  }

  void _dragBy(double relativeDelta) {
    if (_popped) return;

    final AnimationController controller = this.controller!;

    double delta = relativeDelta;
    if (controller.value > 1) {
      final double overshoot = controller.value - 1;
      delta *= 1 / (1 + overshoot * _overdragResistance);
    }
    controller.value -= delta;
  }

  void _endDrag(double relativeVelocity) {
    if (_popped) return;
    final AnimationController controller = this.controller!;
    final double value = controller.value;

    if (value > 1) {
      // Dragged past fully open. Settle back, damping the velocity by the
      // same resistance that was applied while dragging.
      final double overshoot = value - 1;
      final double damped =
          relativeVelocity / (1 + overshoot * _overdragResistance);
      controller.animateWith(
        SpringSimulation(_enterSpring, value, 1, -damped, snapToEnd: true),
      );

      return;
    }

    final bool close = switch (relativeVelocity) {
      > _closeVelocity => true,
      < -_closeVelocity => false,
      _ => value < _closePosition,
    };

    if (close) {
      _releaseVelocity = relativeVelocity;
      navigator?.pop();
    } else {
      controller.animateWith(
        SpringSimulation(
          _enterSpring,
          value,
          1,
          -relativeVelocity,
          snapToEnd: true,
        ),
      );
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedBuilder(
        animation: controller!,
        builder: (context, child) {
          return FractionalTranslation(
            translation: Offset(0, 1 - controller!.value),
            child: child,
          );
        },
        child: Builder(
          builder: (context) {
            // Drag deltas are normalized by the sheet's own height, so the
            // gesture and the route animation share one coordinate space.
            double height() => context.size?.height ?? 1;

            final Widget content = useSheetContainer
                ? SheetContainer(child: builder(context))
                : Material(
                    type: MaterialType.transparency,
                    child: builder(context),
                  );

            return GestureDetector(
              excludeFromSemantics: true,
              onVerticalDragUpdate: (details) {
                _dragBy(details.primaryDelta! / height());
              },
              onVerticalDragEnd: (details) {
                _endDrag(details.velocity.pixelsPerSecond.dy / height());
              },
              onVerticalDragCancel: () {
                _endDrag(0);
              },
              child: SizedBox(
                width: double.infinity,
                child: content,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The surface for sheets shown with [showSpringBottomSheet]: theme surface
/// color with rounded top corners matching [AppTheme.borderRadius] (20.0).
class SheetContainer extends StatelessWidget {
  const SheetContainer({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      type: MaterialType.transparency,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(20),
        ),
        child: ColoredBox(
          color: isDark ? AppColors.darkSurface : AppColors.surface,
          child: child,
        ),
      ),
    );
  }
}

/// An animation that forwards [parent] with its value clamped to the range
/// 0.0 to 1.0, for consumers such as the modal barrier that should not see
/// values past fully open.
class _ClampedAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _ClampedAnimation(this.parent);

  @override
  final Animation<double> parent;

  @override
  double get value => parent.value.clamp(0.0, 1.0);
}
```

### 2. Switch photo source picker in `lib/features/listings/presentation/screens/listing_form_screen.dart`

Add the import after line 13:

```dart
import 'package:tugtog/shared/widgets/interactive_card.dart';
import 'package:tugtog/shared/widgets/spring_bottom_sheet.dart';
```

Replace lines 224-242:

```dart
    final action = await showSpringBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photos (Continuous)'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
          ],
        ),
      ),
    );
```

### 3. Switch dispute sheet trigger in `lib/features/orders/presentation/widgets/phase_delivered.dart`

Add the import after line 7:

```dart
import 'package:tugtog/features/orders/presentation/widgets/dispute_bottom_sheet.dart';
import 'package:tugtog/shared/widgets/spring_bottom_sheet.dart';
```

Replace lines 222-228 (passing `useSheetContainer: false` so `DisputeBottomSheet` preserves its existing `BackdropFilter` glass surface):

```dart
              showSpringBottomSheet<void>(
                context: context,
                useSheetContainer: false,
                builder: (context) =>
                    DisputeBottomSheet(orderId: widget.order['id'] as String),
              );
```

### 4. Switch info sheet in `lib/features/profile/presentation/screens/settings_screen.dart`

Add the import after line 10:

```dart
import 'package:tugtog/shared/widgets/forgot_password_sheet.dart';
import 'package:tugtog/shared/widgets/spring_bottom_sheet.dart';
```

Replace lines 63-69 (`showModalBottomSheet` plus its now-redundant `backgroundColor` and `shape` arguments, which `SheetContainer` provides):

```dart
    showSpringBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
```

Keep lines 70-144 unchanged.

### 5. Remove duplicate surface decoration in `lib/features/scanner/presentation/widgets/price_input_sheet.dart`

Replace lines 39-50 with `Padding` only, so `SheetContainer` owns the surface color and top corner radius without creating corner mismatches:

```dart
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 24,
        right: 24,
        top: 24,
      ),
      child: SafeArea(
```

### 6. Switch the 4 non-scrolling sheets in `lib/features/scanner/presentation/screens/scan_listing_screen.dart`

Add the import after line 24:

```dart
import 'package:tugtog/features/scanner/presentation/widgets/scan_defaults_configurator.dart';
import 'package:tugtog/shared/widgets/spring_bottom_sheet.dart';
```

**6a.** Replace `_editPrice` (lines 593-602):

```dart
    showSpringBottomSheet<String>(
      context: context,
      builder: (context) => PriceInputSheet(
        title: 'Set Price',
        submitLabel: 'SAVE PRICE',
        initialValue: initialPrice,
      ),
    ).then((value) {
```

**6b.** Replace `_editCondition` (lines 629-641) so it uses `showSpringBottomSheet` and removes the duplicate `BoxDecoration`:

```dart
    showSpringBottomSheet<dynamic>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        return Padding(
          padding: const EdgeInsets.all(24),
          child: SafeArea(
```

Keep lines 642-696 unchanged.

**6c.** Replace `_batchEditPrice` (lines 730-738):

```dart
    showSpringBottomSheet<String>(
      context: context,
      builder: (context) => PriceInputSheet(
        title: 'Set Price for Selected',
        submitLabel: 'APPLY TO ${_selectedIndexes.length} ITEMS',
      ),
    ).then((value) {
```

**6d.** Replace `_batchEditCondition` (lines 764-776) so it uses `showSpringBottomSheet` and removes the duplicate `BoxDecoration`:

```dart
    showSpringBottomSheet<dynamic>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        return Padding(
          padding: const EdgeInsets.all(24),
          child: SafeArea(
```

Keep lines 777-824 unchanged.

## Check it

- `dart analyze` exits clean.
- `grep -c "showSpringBottomSheet" lib/shared/widgets/spring_bottom_sheet.dart` → at least `1`
- `grep -c "showModalBottomSheet" lib/features/listings/presentation/screens/listing_form_screen.dart` → `0`
- `grep -c "showSpringBottomSheet" lib/features/listings/presentation/screens/listing_form_screen.dart` → `1`
- `grep -c "showModalBottomSheet" lib/features/orders/presentation/widgets/phase_delivered.dart` → `0`
- `grep -c "showSpringBottomSheet" lib/features/orders/presentation/widgets/phase_delivered.dart` → `1`
- `grep -c "showModalBottomSheet" lib/features/profile/presentation/screens/settings_screen.dart` → `0`
- `grep -c "showSpringBottomSheet" lib/features/profile/presentation/screens/settings_screen.dart` → `1`
- `grep -c "showSpringBottomSheet" lib/features/scanner/presentation/screens/scan_listing_screen.dart` → `4`
- `grep -c "showModalBottomSheet" lib/features/scanner/presentation/screens/scan_listing_screen.dart` → `2` (only the 2 out-of-scope scrollable sheets: `ScanDefaultsConfigurator` and `_showDraftsSheet`)
- `grep -c "BoxDecoration" lib/features/scanner/presentation/widgets/price_input_sheet.dart` → `0`

## Don't touch

The following 7 `showModalBottomSheet` call sites contain scrollable content (`SingleChildScrollView` or `ListView.builder`), which steals vertical drag gestures and prevents `showSpringBottomSheet` from dismissing on drag:

- `lib/features/chat/presentation/screens/chat_room_screen.dart:631` (`OfferDialogSheet` contains `SingleChildScrollView`)
- `lib/features/explore/presentation/screens/explore_screen.dart:2031` (`SavedSearchesSheet` contains `SingleChildScrollView`)
- `lib/features/explore/presentation/screens/explore_screen.dart:2047` (`_showFilterBottomSheet` contains `SingleChildScrollView`)
- `lib/features/scanner/presentation/screens/scan_listing_screen.dart:1540` (`ScanDefaultsConfigurator` contains `SingleChildScrollView`)
- `lib/features/scanner/presentation/screens/scan_listing_screen.dart:2621` (`_showDraftsSheet` contains `ListView.builder`)
- `lib/shared/widgets/auth_bottom_sheet.dart:23` (`AuthBottomSheet` contains `SingleChildScrollView`)
- `lib/shared/widgets/forgot_password_sheet.dart:16` (`ForgotPasswordSheet` contains `SingleChildScrollView`)

Also do not touch:
- `DraggableScrollableSheet` in `lib/features/scanner/presentation/screens/scan_listing_screen.dart:1593`
- `lib/features/orders/presentation/widgets/dispute_bottom_sheet.dart` (keeps its Liquid Glass `BackdropFilter` surface via `useSheetContainer: false`)
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that all small non-scrolling bottom sheets now open, drag, resist overdragging, and dismiss with smooth spring physics that carry fling velocity, while keeping scrollable sheets untouched. Point them to Settings → tap any info item (or the Scan Listing screen → tap a queued item's price/condition) to feel the new drag-and-fling response.
