# Premium UI/UX Audit Checklist

This checklist tracks the highest-leverage UI/UX improvements needed to bring the app out of the "Cheap" tier and up to a "Premium" standard.

## 1. Haptics (Highest Leverage)
*Goal: Make the app feel alive and physical.*
- [x] Import `package:flutter/services.dart` in `lib/widgets/interactive_card.dart`.
- [x] Add `HapticFeedback.lightImpact()` to `_handleTapDown` inside `InteractiveCard`.
- [x] Import `package:flutter/services.dart` in `lib/widgets/bouncing_button.dart`.
- [x] Add `HapticFeedback.lightImpact()` to `_handleTapDown` inside `BouncingButton`.
- [x] Add `HapticFeedback.mediumImpact()` upon successful barcode scan in `mobile_scanner` implementation.
- [x] Add `HapticFeedback.mediumImpact()` on successful listing publish or checkout.

## 2. Keyboard Behavior
*Goal: Prevent yellow-and-black pixel overflow warnings and allow natural swipe-to-dismiss.*
- [x] Locate `SingleChildScrollView` in `lib/screens/listing_form_screen.dart`.
- [x] Add `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag` to it.
- [x] Ensure `Scaffold` handles the keyboard properly (verify `resizeToAvoidBottomInset` behavior).
- [x] Apply the same `keyboardDismissBehavior` to any other scrollable forms (e.g., Checkout, Edit Profile).

## 3. Press States & Tap Targets
*Goal: Ensure every tappable element provides immediate visual feedback.*
- [x] Locate the "Favorite" heart icon button in `lib/screens/marketplace_feed_screen.dart` (around `_toggleFavorite(listingId)`).
- [x] Replace the raw `GestureDetector` with an `InteractiveCard` or an `InkWell` to show tap feedback.
- [x] Audit the image removal buttons (`Icons.close`) in `listing_form_screen.dart` and wrap them in tap feedback widgets.

## 4. Subtle Animations
*Goal: Smooth out sudden state changes, especially when loading lists.*
- [x] Add `flutter_animate` to `pubspec.yaml`.
- [x] Run `flutter pub get`.
- [x] Apply `flutter_animate` to the `GridView` and horizontal `ListView` items in `marketplace_feed_screen.dart` so they fade in and slide up (e.g., `.animate().fadeIn(duration: 200.ms).slideY(begin: 0.1)`).

## 5. Loading and Empty States
*Goal: Eliminate naked Text empty states and lazy circular loaders.*
- [x] Create a new reusable widget: `lib/widgets/empty_state_view.dart`.
- [x] Design the `EmptyStateView` to include a subtle icon (e.g., Lucide disc), a headline, a sub-description, and an optional `BouncingButton` call-to-action.
- [x] Replace the `Text('No new drops yet.')` in `marketplace_feed_screen.dart` with `EmptyStateView`.
- [x] Evaluate adding the `shimmer` package to replace `CircularProgressIndicator()` on the main marketplace feed.
