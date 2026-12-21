# 006 — Add Reduce Motion guards and explicit implicit curves

- **Status**: DONE
- **Commit**: 7b71980
- **Severity**: MEDIUM
- **Category**: Accessibility / Easing & duration / Performance
- **Estimated scope**: 8 files

## Problem

- `NotificationsScreen._maybeRunPreview` (`lib/features/notifications/presentation/screens/notifications_screen.dart:518-538`) runs an auto-swipe demo even under Reduce Motion.
- `PremiumPaywallScreen._startFeatureTimer` (`lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart:110-117`) auto-rotates features every 4s even under Reduce Motion.
- Implicit `AnimatedContainer` / `AnimatedOpacity` widgets omit `curve` (defaulting to `Curves.linear`): `profile_screen.dart` (`_buildFollowButton`), `explore_screen.dart` (genre chips), `saved_searches_sheet.dart` (genre chips), `bouncing_button.dart` (`AnimatedOpacity`).
- `StatusStepper` (`lib/features/orders/presentation/widgets/status_stepper.dart:120-126`) animates `padding` (layout property) at `300ms`.
- `FriendlyErrorView` (`lib/app/widgets/friendly_error_view.dart:272`) uses default `AnimatedSwitcher` linear fade curves.

## Target

- Guard `_maybeRunPreview()` and paywall timer ticks with `MediaQuery.disableAnimationsOf(context)`.
- Use `AppMotion.easeColor` / `AppMotion.fast` on color-change `AnimatedContainer`s and `AnimatedOpacity`.
- Keep `StatusStepper` padding static (`horizontal: 12, vertical: 12`), use `AppMotion.normal` + `AppMotion.easeOut`.
- Use `AppMotion.easeOut` on `FriendlyErrorView`'s `AnimatedSwitcher` (`switchInCurve`, `switchOutCurve`), `InteractiveCard` (keep `100ms` per `DESIGN.md` §6), and `BouncingButton` (`AppMotion.press` + `AppMotion.easeOut`, keeping opacity transition under Reduce Motion).

## Steps

1. Update `notifications_screen.dart` and `premium_paywall_screen.dart` with Reduce Motion checks (never call `MediaQuery` in `initState`).
2. Wire `AppMotion` tokens into `_buildFollowButton`, genre chips (`explore_screen.dart`, `saved_searches_sheet.dart`), `bouncing_button.dart`, `interactive_card.dart`, `status_stepper.dart`, and `friendly_error_view.dart`.

## Boundaries

- Do NOT remove the one-time Hive flag logic in `NotificationsScreen`.
- Do NOT change `InteractiveCard`'s documented `100ms` press duration (`DESIGN.md` §6).

## Verification

- **Mechanical**: `flutter analyze` exits 0.
- **Feel check**: Toggle Reduce Motion: notifications swipe preview does not run, paywall carousel pauses, disabled button opacity still transitions smoothly. Confirm Follow button and genre chips ease smoothly.
- **Done when**: All 8 files use explicit `AppMotion` curves and Reduce Motion guards.
