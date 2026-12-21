# Fix: Scrolling content collides with the status bar on the Premium Paywall

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/progressive-fade
- **Needs new dependency**: none

## Why

On the TUGTOG Pro paywall, the scroll view extends directly behind the transparent app bar and the system status bar. As users scroll down, headings, cards, and pricing options collide with the clock, signal indicators, battery icon, and back button. Wrapping the scrolling body in a `ProgressiveFade` (`ShaderMask` with a multi-stop top-down alpha gradient) smoothly dissolves content as it slides under the status bar.

## Where

Every `Scaffold` in `lib/` was checked (21 files total, excluding `*.g.dart`, `*.freezed.dart`, `*.gen.dart`, `*.mocks.dart`, and `test/`). Only **1** screen has scrollable content extending behind the status bar without a top fade:

```dart
// lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart:429-439 — current
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        child: Center(
```

And the imports at the top of the same file (for adding the new shared widget import):

```dart
// lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart:1-8 — current
import 'dart:async';
import 'package:flutter/foundation.dart' show kDebugMode;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/core/services/revenuecat_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
```

## The fix

Add a reusable `ProgressiveFade` widget in `lib/shared/widgets/progressive_fade.dart` using the exact multi-stop `ShaderMask` + `BlendMode.dstIn` pattern from the article (using `MediaQuery.sizeOf(context).height` to match TugTog's existing `MediaQuery.*Of(context)` convention in `premium_paywall_screen.dart` lines 423 and 427):

```dart
import 'package:flutter/material.dart';

class ProgressiveFade extends StatelessWidget {
  final Widget child;
  final double height;

  const ProgressiveFade({
    super.key,
    required this.child,
    this.height = 120,
  });

  @override
  Widget build(BuildContext context) {
    final double screenHeight = MediaQuery.sizeOf(context).height;
    final double end = screenHeight > 0
        ? (height / screenHeight).clamp(0.0, 1.0)
        : 0.0;

    return ShaderMask(
      shaderCallback: (Rect bounds) {
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            Color(0x00FFFFFF),
            Color(0x26FFFFFF),
            Color(0x66FFFFFF),
            Color(0xB3FFFFFF),
            Color(0xFFFFFFFF),
          ],
          stops: [
            0.0,
            end * 0.25,
            end * 0.5,
            end * 0.75,
            end,
          ],
        ).createShader(bounds);
      },
      blendMode: BlendMode.dstIn,
      child: child,
    );
  }
}
```

Then wrap the `SingleChildScrollView` body in `PremiumPaywallScreen` with `ProgressiveFade`:

```dart
// lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart — target
      body: ProgressiveFade(
        child: SingleChildScrollView(
          child: Center(
            ...
          ),
        ),
      ),
```

Because the mask is alpha-only (`BlendMode.dstIn` with white stops at opacities `0x00`, `0x26`, `0x66`, `0xB3`, `0xFF`), it works identically in both light and dark modes and lets the `Scaffold`'s `backgroundColor` (`Color(0xFF0F1115)`) show cleanly beneath the status bar.

Match existing shared widget style in `lib/shared/widgets/` (such as `lib/shared/widgets/bouncing_button.dart`, which places `final` fields before a `const` constructor with `super.key` and `required this.child`).

## Steps

1. Create `lib/shared/widgets/progressive_fade.dart` with the following exact contents:

```dart
import 'package:flutter/material.dart';

class ProgressiveFade extends StatelessWidget {
  final Widget child;
  final double height;

  const ProgressiveFade({
    super.key,
    required this.child,
    this.height = 120,
  });

  @override
  Widget build(BuildContext context) {
    final double screenHeight = MediaQuery.sizeOf(context).height;
    final double end = screenHeight > 0
        ? (height / screenHeight).clamp(0.0, 1.0)
        : 0.0;

    return ShaderMask(
      shaderCallback: (Rect bounds) {
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            Color(0x00FFFFFF),
            Color(0x26FFFFFF),
            Color(0x66FFFFFF),
            Color(0xB3FFFFFF),
            Color(0xFFFFFFFF),
          ],
          stops: [
            0.0,
            end * 0.25,
            end * 0.5,
            end * 0.75,
            end,
          ],
        ).createShader(bounds);
      },
      blendMode: BlendMode.dstIn,
      child: child,
    );
  }
}
```

2. Edit `lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart` to import `progressive_fade.dart`.

Target (lines 1–8):

```dart
import 'dart:async';
import 'package:flutter/foundation.dart' show kDebugMode;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/core/services/revenuecat_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
```

Replacement:

```dart
import 'dart:async';
import 'package:flutter/foundation.dart' show kDebugMode;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/core/services/revenuecat_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/shared/widgets/progressive_fade.dart';
```

3. Edit `lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart` to wrap `SingleChildScrollView` in `ProgressiveFade(...)`.

Target (lines 429–438):

```dart
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        child: Center(
```

Replacement:

```dart
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: ProgressiveFade(
        child: SingleChildScrollView(
          child: Center(
```

4. Add the matching closing `),` for `ProgressiveFade` immediately after the closing `),` of `SingleChildScrollView` in `lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart` (right before the closing `);` of `return Scaffold(`). Re-indent the body only as needed so `dart analyze` and formatting remain valid.

## Check it

- `dart analyze` exits clean.
- `grep -c "class ProgressiveFade" lib/shared/widgets/progressive_fade.dart` → `1`
- `grep -c "BlendMode.dstIn" lib/shared/widgets/progressive_fade.dart` → `1`
- `grep -c "import 'package:tugtog/shared/widgets/progressive_fade.dart';" lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart` → `1`
- `grep -c "ProgressiveFade(" lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart` → `1`

## Don't touch

- `lib/app/presentation/main_navigation_screen.dart`: its `Scaffold` body is an `IndexedStack` of tab screens plus a floating bottom nav bar; each child tab handles its own `AppBar` or pinned `SliverAppBar`.
- `lib/app/widgets/force_update_gate.dart`: uses `SafeArea` around a non-scrolling centered `Column`.
- `lib/features/chat/presentation/screens/chat_inbox_screen.dart`: authenticated branch uses a pinned opaque `SliverAppBar` (`backgroundColor` set to `AppColors.darkBackground` / `AppColors.background`); unauthenticated branch uses a standard `AppBar`.
- `lib/features/listings/presentation/screens/in_app_camera_screen.dart`: non-scrolling camera viewfinder wrapped in `SafeArea`.
- `lib/features/scanner/presentation/screens/scan_listing_screen.dart`: non-scrolling camera scanner background with overlay sheet.
- `lib/app/theme/app_theme.dart`: sets `AppBarTheme.backgroundColor: Colors.transparent` globally, but without `extendBodyBehindAppBar: true` those `Scaffold`s still reserve the app bar slot above their body, so content does not scroll behind the status bar.
- All other screens with a standard `AppBar` (`chat_room_screen.dart`, `open_listing_chat_screen.dart`, `checkout_screen.dart`, `explore_screen.dart`, `watchlist_screen.dart`, `item_details_screen.dart`, `listing_form_screen.dart`, `favorites_screen.dart`, `marketplace_feed_screen.dart`, `notifications_screen.dart`, `order_status_screen.dart`, `edit_profile_screen.dart`, `profile_screen.dart`, `reviews_screen.dart`, `settings_screen.dart`).
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that scrolling content on the TUGTOG Pro paywall now fades smoothly beneath the status bar and transparent back button instead of colliding with system icons, and suggest opening the TUGTOG Pro paywall screen and scrolling down to see the effect.
