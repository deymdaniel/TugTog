# 004 — Fix pill selector easing, GPU slide, and Reduce Motion

- **Status**: DONE
- **Commit**: 7b71980
- **Severity**: HIGH
- **Category**: Easing & duration / Performance / Accessibility
- **Estimated scope**: 2 files (`lib/shared/widgets/media_type_selector.dart`, `lib/features/profile/presentation/screens/profile_screen.dart`)

## Problem

- `MediaTypeSelector` (`lib/shared/widgets/media_type_selector.dart:67-82`) uses `AnimatedPositioned` (layout `left` per frame) and `Curves.easeOutBack` at `200ms` for tap/drag press scale.
- `ProfileTabBar` (`lib/features/profile/presentation/screens/profile_screen.dart:1949-1953`) uses `Curves.easeOutBack` at `200ms` and ignores `MediaQuery.disableAnimationsOf(context)`.

## Target

- Keep the documented `0.90` press scale (`DESIGN.md` §9).
- Swap `Curves.easeOutBack` (`200ms`) for `AppMotion.easeOut` (`120ms`).
- In `MediaTypeSelector`, replace `AnimatedPositioned` with GPU-composited `Positioned.fill` → `Align` → `FractionallySizedBox(widthFactor: 1 / types.length, heightFactor: 1.0)` → `AnimatedSlide(offset: Offset(selectedIndex.toDouble(), 0), duration: disableAnimations ? Duration.zero : AppMotion.normal, curve: AppMotion.easeInOut)`.
- In `ProfileTabBar`, respect `MediaQuery.disableAnimationsOf(context)`.

## Repo conventions to follow

- `DESIGN.md` §9 documents the `0.90` press-scale pill behavior and haptic selection clicks.

## Steps

1. Update `lib/shared/widgets/media_type_selector.dart` to import `AppMotion`, replace `AnimatedPositioned` with `AnimatedSlide`, and use `AppMotion.press` + `AppMotion.easeOut` on `AnimatedScale`.
2. Update `ProfileTabBar` in `lib/features/profile/presentation/screens/profile_screen.dart` to read `disableAnimations`, use `AppMotion.press` + `AppMotion.easeOut`.

## Boundaries

- Do NOT remove `HapticFeedback.selectionClick()` or change tab indicator colors/radii.
- Do NOT change `TabController.animation.value` binding in `ProfileTabBar`.

## Verification

- **Mechanical**: `flutter analyze` exits 0.
- **Feel check**: Tap and drag across `All / CDs / Vinyls` and Profile tabs; confirm crisp press scale without overshoot bounce and smooth sliding pill. Confirm Reduce Motion disables press scale and pill slide.
- **Done when**: Zero `Curves.easeOutBack` or `AnimatedPositioned` remain in either widget.
