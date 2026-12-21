# Fix: Vertical lists and feeds don't show a scrollbar while scrolling
> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if" happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/scrollbars
- **Needs new dependency**: none

## Why

On mobile, Flutter does not automatically show scrollbars on vertically scrollable widgets, so TugTog users browsing long feeds, search results, chat threads, notifications, and settings get no visual cue for where they are in the list or how much content remains. Adding an app-wide `AlwaysScrollbarBehavior` on `MaterialApp.scrollBehavior` enables scrollbars across all vertical scrollables without risking duplicate-scrollbar clashes on desktop or editing 22 separate files.

## Where

TugTog has a single `MaterialApp` with no `scrollBehavior` override, and zero `Scrollbar` or `CupertinoScrollbar` widgets anywhere in `lib/`:

```dart
// lib/app/app.dart:79-95 — current
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: _env.appDisplayName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      builder: (context, child) => FlavorBanner(
        environment: _env.environment,
        child: GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: child!,
        ),
      ),
      home: const ForceUpdateGate(child: MainNavigationScreen()),
      onGenerateRoute: AppRouter.onGenerateRoute,
    );
```

Because there is no app-wide `scrollBehavior` override, the following **22 files** under `lib/` contain vertical scrollables (`ListView`, `SingleChildScrollView`, `CustomScrollView`, or `GridView`) with no scrollbar:

1. `lib/features/chat/presentation/screens/chat_inbox_screen.dart`
2. `lib/features/chat/presentation/screens/chat_room_screen.dart`
3. `lib/features/chat/presentation/widgets/offer_dialog_sheet.dart`
4. `lib/features/checkout/presentation/screens/checkout_screen.dart`
5. `lib/features/explore/presentation/screens/explore_screen.dart`
6. `lib/features/explore/presentation/screens/watchlist_screen.dart`
7. `lib/features/explore/presentation/widgets/saved_searches_sheet.dart`
8. `lib/features/listings/presentation/screens/item_details_screen.dart`
9. `lib/features/listings/presentation/screens/listing_form_screen.dart`
10. `lib/features/marketplace/presentation/screens/favorites_screen.dart`
11. `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart`
12. `lib/features/notifications/presentation/screens/notifications_screen.dart`
13. `lib/features/orders/presentation/screens/order_status_screen.dart`
14. `lib/features/profile/presentation/screens/edit_profile_screen.dart`
15. `lib/features/profile/presentation/screens/profile_screen.dart`
16. `lib/features/profile/presentation/screens/reviews_screen.dart`
17. `lib/features/profile/presentation/screens/settings_screen.dart`
18. `lib/features/scanner/presentation/screens/scan_listing_screen.dart`
19. `lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart`
20. `lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart`
21. `lib/shared/widgets/auth_bottom_sheet.dart`
22. `lib/shared/widgets/forgot_password_sheet.dart`

Representative vertical scrollables confirmed without a wrapping `Scrollbar`:

```dart
// lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:499-504 — current
      body: RefreshIndicator(
        onRefresh: () => _fetchListings(isRefresh: true),
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
```

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1022-1029 — current
                : RefreshIndicator(
                    onRefresh: () => _fetchListings(page: 0),
                    child: CustomScrollView(
                      controller: _scrollController,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
```

```dart
// lib/features/chat/presentation/screens/chat_inbox_screen.dart:302-308 — current
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
```

```dart
// lib/features/notifications/presentation/screens/notifications_screen.dart:205-209 — current
          : RefreshIndicator(
              onRefresh: _fetchNotifications,
              child: ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(vertical: 8),
```

## The fix

The article provides two approaches: manual (`MagicalScrollbar`, for a few screens) and automatic (`AlwaysScrollbarBehavior`, for app-wide scrollbars). Because TugTog has 22 screens and sheets with vertical scrollables and zero existing scrollbars, use the **automatic** approach: subclass `MaterialScrollBehavior` to return a `Scrollbar` in `buildScrollbar`, and pass `const AlwaysScrollbarBehavior()` to `MaterialApp.scrollBehavior` in `lib/app/app.dart`.

Widgets that intentionally override scroll behavior locally—such as single-line `EditableText`, `PageView`, `ListWheelScrollView`, `NestedScrollView`, and `DropdownButton`—automatically stay scrollbar-free.

```dart
// lib/app/app.dart — target (inside _MyAppState.build)
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: _env.appDisplayName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      scrollBehavior: const AlwaysScrollbarBehavior(),
      builder: (context, child) => FlavorBanner(
        environment: _env.environment,
        child: GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: child!,
        ),
      ),
      home: const ForceUpdateGate(child: MainNavigationScreen()),
      onGenerateRoute: AppRouter.onGenerateRoute,
    );
```

```dart
// lib/app/app.dart — target (bottom of file)
class AlwaysScrollbarBehavior extends MaterialScrollBehavior {
  const AlwaysScrollbarBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return Scrollbar(
      controller: details.controller,
      child: child,
    );
  }
}
```

`lib/app/app.dart` already imports `package:flutter/material.dart`, so no new imports are needed.

## Steps

1. In `lib/app/app.dart`, add `scrollBehavior: const AlwaysScrollbarBehavior(),` to `MaterialApp` right after `themeMode: ThemeMode.system,`.

   Replace:

   ```dart
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      builder: (context, child) => FlavorBanner(
   ```

   With:

   ```dart
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      scrollBehavior: const AlwaysScrollbarBehavior(),
      builder: (context, child) => FlavorBanner(
   ```

2. In `lib/app/app.dart`, append `AlwaysScrollbarBehavior` at the end of the file after the closing brace of `_MyAppState`.

   Replace:

   ```dart
      home: const ForceUpdateGate(child: MainNavigationScreen()),
      onGenerateRoute: AppRouter.onGenerateRoute,
    );
  }
}
   ```

   With:

   ```dart
      home: const ForceUpdateGate(child: MainNavigationScreen()),
      onGenerateRoute: AppRouter.onGenerateRoute,
    );
  }
}

class AlwaysScrollbarBehavior extends MaterialScrollBehavior {
  const AlwaysScrollbarBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return Scrollbar(
      controller: details.controller,
      child: child,
    );
  }
}
   ```

## Check it

- `dart analyze` exits clean.
- `grep -c "scrollBehavior: const AlwaysScrollbarBehavior()," lib/app/app.dart` → `1`
- `grep -c "class AlwaysScrollbarBehavior extends MaterialScrollBehavior" lib/app/app.dart` → `1`
- `grep -c "controller: details.controller," lib/app/app.dart` → `1`

## Don't touch

- Do not manually wrap individual `ListView`, `SingleChildScrollView`, `CustomScrollView`, or `GridView` widgets in the 22 feature/shared files with `Scrollbar`—the app-wide `AlwaysScrollbarBehavior` handles them all and avoids duplicate scrollbars.
- Do not touch `lib/features/orders/presentation/widgets/status_stepper.dart` (it only scrolls horizontally with `Axis.horizontal`).
- Do not change `lib/app/theme/app_theme.dart` (scrollbar styling/theme overrides are out of scope for this rule).
- No new dependencies.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code in `lib/app/app.dart` doesn't match the quoted excerpt in "Where" (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- Any check in "Check it" fails twice.

## When you're done

Tell the developer, in two or three sentences, that vertically scrollable lists, feeds, forms, and sheets across the app now display a scrollbar while scrolling without duplicating scrollbars on desktop, and suggest opening the Marketplace feed or Explore screen and scrolling down to see it.
