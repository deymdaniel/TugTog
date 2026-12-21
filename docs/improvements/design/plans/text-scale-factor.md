# Fix: Larger device text sizes can overflow and break app layouts
> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/text-scale-factor
- **Needs new dependency**: none

## Why

Some users increase their device's text size for accessibility or difficulty reading small text, which can cause layout overflows and broken screens across TugTog. Right now `MaterialApp` does not clamp `MediaQuery.textScaler`, so the app renders at the full system scale factor without an upper bound. Clamping `textScaler` to `maxScaleFactor: 1.1` respects users' preference for slightly larger text while preventing layouts from breaking at high system scales.

## Where

Every affected location across `lib/` (excluding `*.g.dart`, `*.freezed.dart`, `*.gen.dart`, `*.mocks.dart`, and `test/`). A repository-wide search for `textScaler` / `textScaleFactor` returned no matches, and `lib/app/app.dart` is the only `MaterialApp` in the app.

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

## The fix

Override `MediaQuery.textScaler` inside `MaterialApp.builder` using `mediaQueryData.textScaler.clamp(maxScaleFactor: 1.1)`, wrapping the existing `FlavorBanner` and `GestureDetector` so both remain intact and every route, dialog, sheet, and overlay inherits the capped text scale factor.

```dart
// target
      builder: (context, child) {
        final MediaQueryData mediaQueryData = MediaQuery.of(context);

        return MediaQuery(
          data: mediaQueryData.copyWith(
            textScaler: mediaQueryData.textScaler.clamp(
              maxScaleFactor: 1.1,
            ),
          ),
          child: FlavorBanner(
            environment: _env.environment,
            child: GestureDetector(
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: child!,
            ),
          ),
        );
      },
```

Note from the article: `1.1` is a practical starting cap that most apps handle without layout breaks. After applying this change, run the app with an enlarged device text size (for example 1.8x) to confirm the capped 1.1x rendering does not overflow on TugTog's screens. Only lower the cap to `1.0` if a screen still breaks at `1.1` and cannot be adjusted.

## Steps

1. In `lib/app/app.dart`, update the `MaterialApp.builder` at lines 86–92 to wrap the existing `FlavorBanner` and `GestureDetector` in a `MediaQuery` that clamps `textScaler` to `maxScaleFactor: 1.1`.

   Replace:
   ```dart
      builder: (context, child) => FlavorBanner(
        environment: _env.environment,
        child: GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: child!,
        ),
      ),
   ```

   With:
   ```dart
      builder: (context, child) {
        final MediaQueryData mediaQueryData = MediaQuery.of(context);

        return MediaQuery(
          data: mediaQueryData.copyWith(
            textScaler: mediaQueryData.textScaler.clamp(
              maxScaleFactor: 1.1,
            ),
          ),
          child: FlavorBanner(
            environment: _env.environment,
            child: GestureDetector(
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: child!,
            ),
          ),
        );
      },
   ```

## Check it

- `dart analyze` exits clean.
- `grep -c "textScaler.clamp(" lib/app/app.dart` → `1`
- `grep -c "maxScaleFactor: 1.1" lib/app/app.dart` → `1`
- `grep -c "FlavorBanner(" lib/app/app.dart` → `1`
- `grep -c "FocusManager.instance.primaryFocus?.unfocus()" lib/app/app.dart` → `1`

## Don't touch

- `lib/app/widgets/flavor_banner.dart` — already handles non-production corner ribbons and does not need to change.
- `lib/app/widgets/force_update_gate.dart` — inherits the clamped `MediaQuery` automatically from `MaterialApp.builder`.
- `lib/app/bootstrap.dart` — `MyApp` is already the root widget inside `ProviderScope`.
- Any screen-level `MediaQuery.of(context)` calls (such as keyboard `viewInsets.bottom`, screen `size.height`, or status bar `padding.top` in `lib/features/**` and `lib/shared/**`) — none of them override `textScaler`.
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that TugTog now respects slightly larger device text sizes up to 1.1x while capping higher system scales so layouts do not overflow, and that they can open the app with the device text size turned up (such as 1.8x in iOS Accessibility settings or Android Display size & text) and check the main navigation screens to confirm nothing breaks.
