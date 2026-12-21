# 001 — Introduce shared AppMotion tokens

- **Status**: DONE
- **Commit**: 7b71980
- **Severity**: LOW
- **Category**: Cohesion & tokens
- **Estimated scope**: 1 new file (`lib/core/theme/app_motion.dart`)

## Problem

Motion curves, durations, and spring physics are hand-typed inline across 14+ files (e.g., `Curves.easeOutCubic`, `Curves.easeOutBack`, `Duration(milliseconds: 200)`, local `SpringDescription` constants in `lib/shared/widgets/spring_bottom_sheet.dart:50-59`). Without a shared token source, components drift in feel and curve tuning.

## Target

Create `lib/core/theme/app_motion.dart` defining:

- `easeOut = Cubic(0.23, 1.0, 0.32, 1.0)` (strong ease-out for UI)
- `easeInOut = Cubic(0.77, 0.0, 0.175, 1.0)` (strong ease-in-out for on-screen movement)
- `easeDrawer = Cubic(0.32, 0.72, 0.0, 1.0)` (iOS-like drawer curve)
- `easeColor = Curves.ease` (color/opacity transitions)
- `press = Duration(milliseconds: 120)`
- `fast = Duration(milliseconds: 150)`
- `normal = Duration(milliseconds: 200)`
- `sheetEnter = Duration(milliseconds: 300)`
- `sheetExit = Duration(milliseconds: 200)`
- `sheetEnterSpring = SpringDescription(mass: 1, stiffness: 438.6, damping: 41.9)`
- `sheetExitSpring = SpringDescription(mass: 1, stiffness: 987.0, damping: 62.8)`

## Repo conventions to follow

- Core theme tokens live in `lib/core/theme/` alongside `app_colors.dart` (abstract final utility class pattern).

## Steps

1. Create `lib/core/theme/app_motion.dart` with the exact `AppMotion` class above.

## Boundaries

- Do NOT modify existing widgets in this plan; plans `002`–`008` wire them up.
- Do NOT add new dependencies.

## Verification

- **Mechanical**: `flutter analyze` exits 0 with no warnings.
- **Feel check**: N/A (token definitions only).
- **Done when**: `lib/core/theme/app_motion.dart` exists and passes `flutter analyze`.
