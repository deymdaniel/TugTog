# 003 — Add Reduce Motion support to SpringSheetRoute

- **Status**: DONE
- **Commit**: 7b71980
- **Severity**: HIGH
- **Category**: Accessibility
- **Estimated scope**: 1 file (`lib/shared/widgets/spring_bottom_sheet.dart`)

## Problem

`SpringSheetRoute` in `lib/shared/widgets/spring_bottom_sheet.dart` ignores `MediaQuery.disableAnimationsOf(context)`. Users with Reduce Motion enabled still receive full-height vertical spring translation on every modal bottom sheet. It also duplicates spring and duration constants locally instead of referencing `AppMotion`.

## Target

- Import `package:tugtog/core/theme/app_motion.dart`.
- Reuse `AppMotion.sheetEnterSpring`, `AppMotion.sheetExitSpring`, `AppMotion.sheetEnter`, `AppMotion.sheetExit`.
- In `buildPage`, read `final disableAnimations = MediaQuery.disableAnimationsOf(context);`. When true, render `Opacity(opacity: controller!.value.clamp(0.0, 1.0), child: child)` instead of `FractionalTranslation`.

## Repo conventions to follow

- Reduced motion drops movement/position changes while keeping opacity comprehension.

## Steps

1. Import `package:tugtog/core/theme/app_motion.dart`.
2. Replace local `_enterSpring`, `_exitSpring`, `transitionDuration`, `reverseTransitionDuration` values with `AppMotion` tokens.
3. Branch on `disableAnimations` inside `AnimatedBuilder` in `buildPage`.

## Boundaries

- Do NOT change drag physics, overdrag resistance, or barrier behavior.

## Verification

- **Mechanical**: `flutter analyze` and `flutter test` pass.
- **Feel check**: Open and dismiss any `showSpringBottomSheet` with Reduce Motion enabled — confirm it fades smoothly with zero vertical slide. Disable Reduce Motion and confirm spring slide & fling velocity still work.
- **Done when**: `SpringSheetRoute` checks `MediaQuery.disableAnimationsOf(context)` and uses `AppMotion` sheet tokens.
