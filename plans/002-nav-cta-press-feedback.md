# 002 — Fix floating `+` CTA press feedback

- **Status**: DONE
- **Commit**: 7b71980
- **Severity**: HIGH
- **Category**: Easing & duration / Physicality
- **Estimated scope**: 1 file (`lib/app/presentation/main_navigation_screen.dart`)

## Problem

In `lib/app/presentation/main_navigation_screen.dart`, the floating `+` button uses `Curves.easeOutBack` (overshoot bounce) at `200ms` (over the 100–160ms button press budget) and scales down to `0.88` (too aggressive vs 0.95–0.98). Its sibling `AnimatedContainer` also runs `200ms`.

## Target

- Import `package:tugtog/core/theme/app_motion.dart`.
- Press scale: `0.95` (matching `BouncingButton`).
- `AnimatedScale` & `AnimatedContainer`: `duration: disableAnimations ? Duration.zero : AppMotion.press` (`120ms`), `curve: AppMotion.easeOut` (`Cubic(0.23, 1.0, 0.32, 1.0)`).

## Repo conventions to follow

- Matches `lib/shared/widgets/bouncing_button.dart` (`0.95` scale, `120ms`, strong ease-out).
- Respects `MediaQuery.disableAnimationsOf(context)`.

## Steps

1. Import `package:tugtog/core/theme/app_motion.dart` in `lib/app/presentation/main_navigation_screen.dart`.
2. Update the floating `+` button `AnimatedScale` to `scale: disableAnimations ? 1.0 : (_isAddButtonPressed ? 0.95 : 1.0)`, `duration: disableAnimations ? Duration.zero : AppMotion.press`, `curve: AppMotion.easeOut`.
3. Update the nested `AnimatedContainer` to `duration: disableAnimations ? Duration.zero : AppMotion.press`, `curve: AppMotion.easeOut`.

## Boundaries

- Do NOT alter the `BackdropFilter`, colors, or navigation handler.
- Do NOT touch `_pressedIndex` (needed for slide haptics).

## Verification

- **Mechanical**: `flutter analyze` and `flutter test test/widget_test.dart` pass.
- **Feel check**: Tap and hold the floating `+` button; confirm subtle `0.95` press without overshoot bounce and crisp release. Check under Reduce Motion that scale stays `1.0`.
- **Done when**: No `Curves.easeOutBack` remains in `main_navigation_screen.dart`.
