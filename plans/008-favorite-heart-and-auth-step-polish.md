# 008 — Add favorite heart confirmation pulse and auth step AnimatedSize

- **Status**: DONE
- **Commit**: 7b71980
- **Severity**: LOW
- **Category**: Missed opportunities (M2 & M3)
- **Estimated scope**: 3 files (`lib/shared/widgets/listing_card.dart`, `lib/shared/widgets/auth_bottom_sheet.dart`, `lib/shared/widgets/forgot_password_sheet.dart`)

## Problem

- `ListingCard` (`lib/shared/widgets/listing_card.dart:237-245`) swaps the favorite heart icon/color instantaneously with no confirmation pulse on like.
- `AuthBottomSheet` and `ForgotPasswordSheet` switch between credential entry and 6-digit OTP steps, causing the sheet height to jump abruptly.

## Target

- In `ListingCard`, extract `_FavoriteHeartIcon` (`StatefulWidget`, `SingleTickerProviderStateMixin`):
  - `AnimationController(vsync: this, duration: AppMotion.fast, value: 1.0)` (starts at `1.0` so mount/scroll recycling never animates).
  - `Tween<double>(begin: 0.85, end: 1.0)` curved with `AppMotion.easeOut`.
  - In `didUpdateWidget`, when `!oldWidget.isFavorited && widget.isFavorited && !MediaQuery.disableAnimationsOf(context)`, call `_controller.forward(from: 0.0)`.
- In `AuthBottomSheet` and `ForgotPasswordSheet`, wrap the form `Column` in `AnimatedSize(duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.normal, curve: AppMotion.easeOut, alignment: Alignment.topCenter, child: ...)`.

## Steps

1. Update `lib/shared/widgets/listing_card.dart` to import `AppMotion` and use `_FavoriteHeartIcon`.
2. Update `lib/shared/widgets/auth_bottom_sheet.dart` and `lib/shared/widgets/forgot_password_sheet.dart` to import `AppMotion` and wrap the step `Column` with `AnimatedSize`.

## Boundaries

- Do NOT animate `ListingCard` on initial mount or scroll recycling.
- Do NOT re-add `flutter_animate` or decorative icon bounces.

## Verification

- **Mechanical**: `flutter analyze` exits 0.
- **Feel check**: Tap the heart on a listing card (confirm subtle pulse only when transitioning unliked → liked, never while scrolling). Switch between Sign In / Verify Email and Request Code / Reset Password (confirm smooth height resize).
- **Done when**: Both polish behaviors work cleanly and respect Reduce Motion.
