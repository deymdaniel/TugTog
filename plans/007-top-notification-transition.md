# 007 — Animate top notification banner enter/exit

- **Status**: DONE
- **Commit**: 7b71980
- **Severity**: MEDIUM
- **Category**: Missed opportunity (M1)
- **Estimated scope**: 1 file (`lib/shared/widgets/app_snackbar.dart`)

## Problem

`AppSnackBar.showTopNotification` (`lib/shared/widgets/app_snackbar.dart:126-246`) inserts and removes a raw `OverlayEntry` with zero transition, causing notifications to teleport in at the top edge and vanish abruptly after 4 seconds.

## Target

Wrap the overlay banner in a private `_AnimatedTopNotification` `StatefulWidget` (`SingleTickerProviderStateMixin`):
- `AnimationController(vsync: this, duration: AppMotion.normal, reverseDuration: AppMotion.fast)` (`200ms` in, `150ms` out).
- `CurvedAnimation(parent: _controller, curve: AppMotion.easeOut, reverseCurve: AppMotion.easeOut)`.
- Forward on `initState()`, 4-second `Timer` calls `_dismiss()`.
- `_dismiss()` guards against double-invocation with `_isDismissing`, cancels the timer, awaits `_controller.reverse()`, and calls `onDismissed()` to remove the `OverlayEntry` if mounted.
- Under `MediaQuery.disableAnimationsOf(context)`, use `FadeTransition` only; otherwise `SlideTransition` (`Offset(0, -1)` → `Offset.zero`) + `FadeTransition`.

## Steps

1. Import `dart:async` and `package:tugtog/core/theme/app_motion.dart` in `lib/shared/widgets/app_snackbar.dart`.
2. Extract the banner subtree into `_AnimatedTopNotification` and call `overlayEntry.remove()` from its `onDismissed` callback.

## Boundaries

- Do NOT modify `AppSnackBar.show` (bottom `SnackBar` already animates via `ScaffoldMessenger`).

## Verification

- **Mechanical**: `flutter analyze` exits 0.
- **Feel check**: Trigger `showTopNotification`; confirm smooth slide+fade in from top edge and clean reverse exit on both auto-timeout and tapping `X`. Confirm opacity-only transition under Reduce Motion.
- **Done when**: Top notifications never teleport in or out, and rapid dismissal never throws an overlay error.
