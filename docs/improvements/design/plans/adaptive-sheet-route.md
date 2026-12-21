# Fix: Full-screen scanner modal slides up mechanically instead of using the modern rounded sheet

> **STATUS: DONE**
> Note: Resolved `stupid_simple_sheet: ^0.0.2` exports `StupidSimpleCupertinoSheetRoute(child: ...)` (no `blurBehindBarrier` param) instead of `StupidSimpleGlassSheetRoute`; `lib/core/navigation/adaptive_sheet_route.dart` uses `StupidSimpleCupertinoSheetRoute(child: this)` on iOS.

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/adaptive-sheet-route
- **Needs new dependency**: `stupid_simple_sheet` — provides `StupidSimpleGlassSheetRoute` (iOS 26 rounded glass sheet with pull-down dismissal) and `StupidSimpleSheetRoute` (clean sheet route on Android/other platforms).

## Why

The full-screen barcode scanner modal (`ScanListingScreen`) currently opens from the bottom using a hand-rolled `PageRouteBuilder` slide animation instead of a native-feeling rounded sheet you can pull down to close. On iOS, modern full-screen modals use the rounded iOS 26 sheet look with a top-left close (`X`) button rather than a back arrow, and skip the iOS glass effect on Android for an adaptive feel.

## Where

Every affected location across `lib/` (complete sweep checked for `CupertinoSheetRoute`, `isScrollControlled`, `fullscreenDialog`, `PageRouteBuilder`, and `showModalBottomSheet`; compact content-sized sheets are excluded under **Don't touch**):

```dart
// lib/app/presentation/main_navigation_screen.dart:357-394 — current
                            void navigateToScan() {
                              Navigator.push(
                                context,
                                PageRouteBuilder<void>(
                                  pageBuilder:
                                      (
                                        context,
                                        animation,
                                        secondaryAnimation,
                                      ) => const ScanListingScreen(),
                                  transitionsBuilder:
                                      (
                                        context,
                                        animation,
                                        secondaryAnimation,
                                        child,
                                      ) {
                                        const begin = Offset(
                                          0.0,
                                          1.0,
                                        ); // Slide up from bottom
                                        const end = Offset.zero;
                                        const curve = Curves.easeOutCubic;
                                        final tween = Tween(
                                          begin: begin,
                                          end: end,
                                        ).chain(CurveTween(curve: curve));
                                        return SlideTransition(
                                          position: animation.drive(tween),
                                          child: child,
                                        );
                                      },
                                  transitionDuration: disableAnimations
                                      ? Duration.zero
                                      : const Duration(milliseconds: 300),
                                ),
                              );
                            }
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:1425-1468 — current
            // 2. Custom Header (Back button + Title)
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Back',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.maybePop(context);
                          },
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.4),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.15),
                                width: 0.5,
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.arrowLeft,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
```

## The fix

Add `stupid_simple_sheet` and define the article's `WidgetX.asAdaptiveSheetRoute<T>()` extension in `lib/core/navigation/adaptive_sheet_route.dart` (alongside `lib/core/navigation/app_routes.dart`, which holds TugTog's centralized navigation helpers with zero feature imports):

```dart
// target — lib/core/navigation/adaptive_sheet_route.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:stupid_simple_sheet/stupid_simple_sheet.dart';

extension WidgetX on Widget {
  Route<T> asAdaptiveSheetRoute<T>() {
    final bool isIos = defaultTargetPlatform == .iOS;

    if (isIos) {
      return StupidSimpleGlassSheetRoute(
        child: this,
        blurBehindBarrier: false,
      );
    } else {
      return StupidSimpleSheetRoute(
        child: this,
      );
    }
  }
}
```

Then push `ScanListingScreen` with `asAdaptiveSheetRoute<void>()`:

```dart
// target — lib/app/presentation/main_navigation_screen.dart
                            void navigateToScan() {
                              Navigator.of(context).push(
                                const ScanListingScreen().asAdaptiveSheetRoute<void>(),
                              );
                            }
```

And update the modal's top-left dismiss button in `ScanListingScreen` from a back arrow (`LucideIcons.arrowLeft`, `label: 'Back'`) to a close icon (`LucideIcons.x`, `label: 'Close'`), matching the article's tip that modals opening from the bottom show a close (`X`) at the top left, not a back arrow:

```dart
// target — lib/features/scanner/presentation/screens/scan_listing_screen.dart
            // 2. Custom Header (Close button + Title)
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Close',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.maybePop(context);
                          },
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.4),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.15),
                                width: 0.5,
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.x,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
```

## Steps

1. Add the `stupid_simple_sheet` package:
   Run `flutter pub add stupid_simple_sheet` from `/Users/danielbiacan/Desktop/TugTog`.
2. Create `lib/core/navigation/adaptive_sheet_route.dart` with the exact contents below (Dart SDK in `pubspec.yaml` is `^3.11.5`, so `.iOS` dot-shorthand is supported):
   ```dart
   import 'package:flutter/foundation.dart';
   import 'package:flutter/widgets.dart';
   import 'package:stupid_simple_sheet/stupid_simple_sheet.dart';

   extension WidgetX on Widget {
     Route<T> asAdaptiveSheetRoute<T>() {
       final bool isIos = defaultTargetPlatform == .iOS;

       if (isIos) {
         return StupidSimpleGlassSheetRoute(
           child: this,
           blurBehindBarrier: false,
         );
       } else {
         return StupidSimpleSheetRoute(
           child: this,
         );
       }
     }
   }
   ```
3. In `lib/app/presentation/main_navigation_screen.dart`, add the import right after line 9 (`import 'package:tugtog/core/theme/app_colors.dart';`):
   ```dart
   import 'package:tugtog/core/navigation/adaptive_sheet_route.dart';
   ```
4. In `lib/app/presentation/main_navigation_screen.dart`, replace `navigateToScan()` (lines 357-394):
   - Replace:
     ```dart
                                 void navigateToScan() {
                                   Navigator.push(
                                     context,
                                     PageRouteBuilder<void>(
                                       pageBuilder:
                                           (
                                             context,
                                             animation,
                                             secondaryAnimation,
                                           ) => const ScanListingScreen(),
                                       transitionsBuilder:
                                           (
                                             context,
                                             animation,
                                             secondaryAnimation,
                                             child,
                                           ) {
                                             const begin = Offset(
                                               0.0,
                                               1.0,
                                             ); // Slide up from bottom
                                             const end = Offset.zero;
                                             const curve = Curves.easeOutCubic;
                                             final tween = Tween(
                                               begin: begin,
                                               end: end,
                                             ).chain(CurveTween(curve: curve));
                                             return SlideTransition(
                                               position: animation.drive(tween),
                                               child: child,
                                             );
                                           },
                                       transitionDuration: disableAnimations
                                           ? Duration.zero
                                           : const Duration(milliseconds: 300),
                                     ),
                                   );
                                 }
     ```
   - With:
     ```dart
                                 void navigateToScan() {
                                   Navigator.of(context).push(
                                     const ScanListingScreen()
                                         .asAdaptiveSheetRoute<void>(),
                                   );
                                 }
     ```
   - Note: `disableAnimations` is still used elsewhere in `build()` (lines 253, 262, 267, 293, 301, 310, 318, 407, 410, 415), so leave its declaration untouched.
5. In `lib/features/scanner/presentation/screens/scan_listing_screen.dart` (lines 1425-1468), change the top-left header button from a back arrow to a close (`X`) button:
   - Replace:
     ```dart
                 // 2. Custom Header (Back button + Title)
                 Positioned(
                   top: MediaQuery.of(context).padding.top + 8,
                   left: 16,
                   right: 16,
                   child: Row(
                     children: [
                       Semantics(
                         button: true,
                         label: 'Back',
     ```
     and:
     ```dart
                                 child: const Icon(
                                   LucideIcons.arrowLeft,
                                   color: Colors.white,
                                   size: 24,
                                 ),
     ```
   - With:
     ```dart
                 // 2. Custom Header (Close button + Title)
                 Positioned(
                   top: MediaQuery.of(context).padding.top + 8,
                   left: 16,
                   right: 16,
                   child: Row(
                     children: [
                       Semantics(
                         button: true,
                         label: 'Close',
     ```
     and:
     ```dart
                                 child: const Icon(
                                   LucideIcons.x,
                                   color: Colors.white,
                                   size: 24,
                                 ),
     ```

## Check it

1. Run `dart analyze` — exits clean with zero errors or warnings.
2. Confirm `stupid_simple_sheet` is declared in `pubspec.yaml`:
   `grep -c "stupid_simple_sheet" pubspec.yaml` → `1`
3. Confirm the extension exists in `lib/core/navigation/adaptive_sheet_route.dart`:
   `grep -c "asAdaptiveSheetRoute" lib/core/navigation/adaptive_sheet_route.dart` → `1`
4. Confirm `PageRouteBuilder` is gone from `lib/app/presentation/main_navigation_screen.dart`:
   `grep -c "PageRouteBuilder" lib/app/presentation/main_navigation_screen.dart` → `0`
5. Confirm `asAdaptiveSheetRoute` is used in `lib/app/presentation/main_navigation_screen.dart`:
   `grep -c "asAdaptiveSheetRoute" lib/app/presentation/main_navigation_screen.dart` → `1`
6. Confirm `LucideIcons.arrowLeft` is gone from `lib/features/scanner/presentation/screens/scan_listing_screen.dart`:
   `grep -c "LucideIcons.arrowLeft" lib/features/scanner/presentation/screens/scan_listing_screen.dart` → `0`

## Don't touch

- Compact, content-sized `showModalBottomSheet(isScrollControlled: true)` sheets — these use `isScrollControlled: true` for keyboard avoidance (`viewInsets.bottom`) and `mainAxisSize: MainAxisSize.min`, so they belong to the `smooth-draggable-bottom-sheets` rule, not this one:
  - `lib/features/chat/presentation/screens/chat_room_screen.dart:631` (`OfferDialogSheet`)
  - `lib/features/explore/presentation/screens/explore_screen.dart:2031` (`SavedSearchesSheet`)
  - `lib/features/explore/presentation/screens/explore_screen.dart:2047` (filter bottom sheet)
  - `lib/features/orders/presentation/widgets/phase_delivered.dart:222` (`DisputeBottomSheet`)
  - `lib/features/scanner/presentation/screens/scan_listing_screen.dart:593` (`PriceInputSheet` in `_editPrice`)
  - `lib/features/scanner/presentation/screens/scan_listing_screen.dart:730` (`PriceInputSheet` in `_batchEditPrice`)
  - `lib/features/scanner/presentation/screens/scan_listing_screen.dart:1540` (`ScanDefaultsConfigurator` — `mainAxisSize: MainAxisSize.min` translucent blurred sheet without a `Scaffold`/`Material` root wrapper)
  - `lib/features/scanner/presentation/screens/scan_listing_screen.dart:2621` (`_showDraftsSheet`)
  - `lib/shared/widgets/auth_bottom_sheet.dart:23` (`AuthBottomSheet`)
  - `lib/shared/widgets/forgot_password_sheet.dart:16` (`ForgotPasswordSheet`)
- Non-scrolling `showModalBottomSheet` calls:
  - `lib/features/scanner/presentation/screens/scan_listing_screen.dart:629` (`_editCondition`)
  - `lib/features/scanner/presentation/screens/scan_listing_screen.dart:764` (`_batchEditCondition`)
  - `lib/features/listings/presentation/screens/listing_form_screen.dart:224` (`_pickImage` action sheet)
  - `lib/features/profile/presentation/screens/settings_screen.dart:63` (info sheet)
- No new dependencies other than `stupid_simple_sheet` declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in **Where** doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- `stupid_simple_sheet` fails to resolve against the project's Flutter/Dart SDK constraints (`sdk: ^3.11.5`) or conflicts with an existing package.
- The fix seems to require touching something in **Don't touch**.
- Any check fails twice.

## When you're done

Tell the developer, in two or three sentences, that the full-screen barcode scanner now opens as a modern rounded sheet that you can pull down to close (using the rounded glass sheet style on iOS and a clean adaptive sheet on Android), with a close (`X`) button at the top left instead of a back arrow. To see it, tap the center `+` button on the bottom navigation bar to open the barcode scanner.
