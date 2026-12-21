# Fix: Material ripple and press-overlay flashes clash with TugTog's custom tap feel
> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/strip-material-tap-effects
- **Needs new dependency**: none

## Why

TugTog uses a custom, tactile design language built around `BouncingButton`, `InteractiveCard`, and `GestureDetector` with light haptics and scale-down feedback. Whenever a Material widget is used (`IconButton`, `TextButton`, `ElevatedButton`, `FilledButton`, `Switch`, `InkWell`, `ListTile`), Flutter's default Material 3 ink ripple and press/hover/focus overlay still flash on tap and clash with that custom feel. Stripping both the global splash properties and each used widget's component-theme `overlayColor` in `AppTheme.lightTheme` and `AppTheme.darkTheme` keeps every interaction consistent in both light and dark mode.

## Where

Two `ThemeData` definitions control the whole app (wired in `lib/app/app.dart:83-84` via `theme: AppTheme.lightTheme` and `darkTheme: AppTheme.darkTheme`). Neither strips global tap effects or component-theme press overlays:

```dart
// lib/app/theme/app_theme.dart:46-100 — current (AppTheme.lightTheme)
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: AppColors.onPrimary,
        secondary: AppColors.secondary,
        tertiary: AppColors.accent,
        onTertiary: AppColors.onAccent,
        surface: AppColors.surface,
        onSurface: AppColors.foreground,
        error: AppColors.error,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      buttonTheme: const ButtonThemeData(
        buttonColor: AppColors.primary,
        textTheme: ButtonTextTheme.primary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.foreground,
          side: const BorderSide(color: AppColors.muted, width: 1.0),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      ),
```

```dart
// lib/app/theme/app_theme.dart:161-214 — current (AppTheme.darkTheme)
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      primaryColor: AppColors.darkPrimary,
      scaffoldBackgroundColor: AppColors.darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.darkPrimary,
        onPrimary: AppColors.darkOnPrimary,
        secondary: AppColors.darkSecondary,
        tertiary: AppColors.darkAccent,
        onTertiary: Colors.white,
        surface: AppColors.darkSurface,
        onSurface: AppColors.darkForeground,
        error: AppColors.error,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.darkForeground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.darkPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkForeground,
          side: const BorderSide(
            color: AppColors.darkTextSecondary,
            width: 1.0,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      ),
```

Material widgets currently used in `lib/` (verified by full sweep, skipping generated files and `test/`):

- **Covered by global properties:** `InkWell` (4 files), `ListTile` (3 files).
- **Need component-theme `overlayColor` / `splashFactory`:** `IconButton` (13 files), `TextButton` (12 files), `ElevatedButton` (6 feature files, already themed in `AppTheme`), `FilledButton` (`lib/app/widgets/force_update_gate.dart:107`), `Switch` (`lib/features/explore/presentation/screens/explore_screen.dart:2180`).
- **Already themed in `AppTheme`:** `OutlinedButton` (add tap-effect stripping inside its existing `styleFrom` so any future usage matches).
- **Not used in `lib/` (intentionally omitted):** `FloatingActionButton`, `NavigationBar`, `TabBar`, `BottomNavigationBar`, `NavigationRail`, `NavigationDrawer`, `Checkbox` (`queue_item_card.dart:132` is a comment above a custom `GestureDetector` circle), `Radio`, `Slider`, `MenuAnchor`/`MenuButton`, `SegmentedButton`, `ToggleButtons`, `SearchBar`, `PopupMenuButton`, `Chip`/`FilterChip`/`ActionChip`/`ChoiceChip`/`InputChip`.

## The fix

Add a shared `static final ButtonStyle _noSplash` helper on `AppTheme`, set all five global ripple/overlay properties on both `lightTheme` and `darkTheme`, add component themes for `iconButtonTheme`, `textButtonTheme`, `filledButtonTheme`, and `switchTheme`, and add `overlayColor: Colors.transparent` and `splashFactory: NoSplash.splashFactory` directly inside the existing `ElevatedButton.styleFrom(...)` and `OutlinedButton.styleFrom(...)` calls in both themes:

```dart
// target helper on AppTheme
  static final ButtonStyle _noSplash = ButtonStyle(
    overlayColor: WidgetStateProperty.all(Colors.transparent),
    splashFactory: NoSplash.splashFactory,
  );
```

```dart
// target globals on ThemeData (both lightTheme and darkTheme)
      splashColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
```

```dart
// target component themes on ThemeData (both lightTheme and darkTheme)
      iconButtonTheme: IconButtonThemeData(style: _noSplash),
      textButtonTheme: TextButtonThemeData(style: _noSplash),
      filledButtonTheme: FilledButtonThemeData(style: _noSplash),
      switchTheme: SwitchThemeData(
        overlayColor: WidgetStateProperty.all(Colors.transparent),
      ),
```

And inside each existing `ElevatedButton.styleFrom(...)` and `OutlinedButton.styleFrom(...)` add:

```dart
          overlayColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
```

## Steps

1. In `lib/app/theme/app_theme.dart`, add the shared `_noSplash` helper right after `_pageTransitionsTheme` (line 37).

   Target:

   ```dart
     static const PageTransitionsTheme _pageTransitionsTheme =
         PageTransitionsTheme(
           builders: {
             TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
             TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
           },
         );
   ```

   Replacement:

   ```dart
     static const PageTransitionsTheme _pageTransitionsTheme =
         PageTransitionsTheme(
           builders: {
             TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
             TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
           },
         );

     static final ButtonStyle _noSplash = ButtonStyle(
       overlayColor: WidgetStateProperty.all(Colors.transparent),
       splashFactory: NoSplash.splashFactory,
     );
   ```

2. In `lib/app/theme/app_theme.dart`, inside `AppTheme.lightTheme`, add the five global tap-effect overrides, add `iconButtonTheme`, `textButtonTheme`, `filledButtonTheme`, and `switchTheme`, and add `overlayColor` and `splashFactory` inside the existing `elevatedButtonTheme` and `outlinedButtonTheme`.

   Target:

   ```dart
     static ThemeData get lightTheme {
       return ThemeData(
         useMaterial3: true,
         brightness: Brightness.light,
         primaryColor: AppColors.primary,
         scaffoldBackgroundColor: AppColors.background,
         colorScheme: const ColorScheme.light(
   ```

   Replacement:

   ```dart
     static ThemeData get lightTheme {
       return ThemeData(
         useMaterial3: true,
         brightness: Brightness.light,
         primaryColor: AppColors.primary,
         scaffoldBackgroundColor: AppColors.background,
         splashColor: Colors.transparent,
         splashFactory: NoSplash.splashFactory,
         highlightColor: Colors.transparent,
         hoverColor: Colors.transparent,
         focusColor: Colors.transparent,
         colorScheme: const ColorScheme.light(
   ```

   Target:

   ```dart
         buttonTheme: const ButtonThemeData(
           buttonColor: AppColors.primary,
           textTheme: ButtonTextTheme.primary,
         ),
         elevatedButtonTheme: ElevatedButtonThemeData(
           style: ElevatedButton.styleFrom(
             backgroundColor: AppColors.primary,
             foregroundColor: AppColors.onPrimary,
             elevation: 0,
             padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
             shape: RoundedRectangleBorder(
               borderRadius: BorderRadius.circular(borderRadius),
             ),
           ),
         ),
         outlinedButtonTheme: OutlinedButtonThemeData(
           style: OutlinedButton.styleFrom(
             foregroundColor: AppColors.foreground,
             side: const BorderSide(color: AppColors.muted, width: 1.0),
             padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
             shape: RoundedRectangleBorder(
               borderRadius: BorderRadius.circular(borderRadius),
             ),
           ),
         ),
   ```

   Replacement:

   ```dart
         buttonTheme: const ButtonThemeData(
           buttonColor: AppColors.primary,
           textTheme: ButtonTextTheme.primary,
         ),
         iconButtonTheme: IconButtonThemeData(style: _noSplash),
         textButtonTheme: TextButtonThemeData(style: _noSplash),
         filledButtonTheme: FilledButtonThemeData(style: _noSplash),
         switchTheme: SwitchThemeData(
           overlayColor: WidgetStateProperty.all(Colors.transparent),
         ),
         elevatedButtonTheme: ElevatedButtonThemeData(
           style: ElevatedButton.styleFrom(
             backgroundColor: AppColors.primary,
             foregroundColor: AppColors.onPrimary,
             elevation: 0,
             overlayColor: Colors.transparent,
             splashFactory: NoSplash.splashFactory,
             padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
             shape: RoundedRectangleBorder(
               borderRadius: BorderRadius.circular(borderRadius),
             ),
           ),
         ),
         outlinedButtonTheme: OutlinedButtonThemeData(
           style: OutlinedButton.styleFrom(
             foregroundColor: AppColors.foreground,
             overlayColor: Colors.transparent,
             splashFactory: NoSplash.splashFactory,
             side: const BorderSide(color: AppColors.muted, width: 1.0),
             padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
             shape: RoundedRectangleBorder(
               borderRadius: BorderRadius.circular(borderRadius),
             ),
           ),
         ),
   ```

3. In `lib/app/theme/app_theme.dart`, inside `AppTheme.darkTheme`, apply the same global tap-effect overrides, component themes, and `styleFrom` overrides.

   Target:

   ```dart
     static ThemeData get darkTheme {
       return ThemeData(
         useMaterial3: true,
         brightness: Brightness.dark,
         primaryColor: AppColors.darkPrimary,
         scaffoldBackgroundColor: AppColors.darkBackground,
         colorScheme: const ColorScheme.dark(
   ```

   Replacement:

   ```dart
     static ThemeData get darkTheme {
       return ThemeData(
         useMaterial3: true,
         brightness: Brightness.dark,
         primaryColor: AppColors.darkPrimary,
         scaffoldBackgroundColor: AppColors.darkBackground,
         splashColor: Colors.transparent,
         splashFactory: NoSplash.splashFactory,
         highlightColor: Colors.transparent,
         hoverColor: Colors.transparent,
         focusColor: Colors.transparent,
         colorScheme: const ColorScheme.dark(
   ```

   Target:

   ```dart
         elevatedButtonTheme: ElevatedButtonThemeData(
           style: ElevatedButton.styleFrom(
             backgroundColor: AppColors.darkPrimary,
             foregroundColor: Colors.white,
             elevation: 0,
             padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
             shape: RoundedRectangleBorder(
               borderRadius: BorderRadius.circular(borderRadius),
             ),
           ),
         ),
         outlinedButtonTheme: OutlinedButtonThemeData(
           style: OutlinedButton.styleFrom(
             foregroundColor: AppColors.darkForeground,
             side: const BorderSide(
               color: AppColors.darkTextSecondary,
               width: 1.0,
             ),
             padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
             shape: RoundedRectangleBorder(
               borderRadius: BorderRadius.circular(borderRadius),
             ),
           ),
         ),
   ```

   Replacement:

   ```dart
         iconButtonTheme: IconButtonThemeData(style: _noSplash),
         textButtonTheme: TextButtonThemeData(style: _noSplash),
         filledButtonTheme: FilledButtonThemeData(style: _noSplash),
         switchTheme: SwitchThemeData(
           overlayColor: WidgetStateProperty.all(Colors.transparent),
         ),
         elevatedButtonTheme: ElevatedButtonThemeData(
           style: ElevatedButton.styleFrom(
             backgroundColor: AppColors.darkPrimary,
             foregroundColor: Colors.white,
             elevation: 0,
             overlayColor: Colors.transparent,
             splashFactory: NoSplash.splashFactory,
             padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
             shape: RoundedRectangleBorder(
               borderRadius: BorderRadius.circular(borderRadius),
             ),
           ),
         ),
         outlinedButtonTheme: OutlinedButtonThemeData(
           style: OutlinedButton.styleFrom(
             foregroundColor: AppColors.darkForeground,
             overlayColor: Colors.transparent,
             splashFactory: NoSplash.splashFactory,
             side: const BorderSide(
               color: AppColors.darkTextSecondary,
               width: 1.0,
             ),
             padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
             shape: RoundedRectangleBorder(
               borderRadius: BorderRadius.circular(borderRadius),
             ),
           ),
         ),
   ```

## Check it

`dart analyze` exits clean.

Each grep is scoped strictly to `lib/app/theme/app_theme.dart`:

- `grep -c "splashFactory: NoSplash.splashFactory" lib/app/theme/app_theme.dart` → `7` (1 in `_noSplash`, 2 globals, 2 in `elevatedButtonTheme`, 2 in `outlinedButtonTheme`)
- `grep -c "splashColor: Colors.transparent" lib/app/theme/app_theme.dart` → `2`
- `grep -c "highlightColor: Colors.transparent" lib/app/theme/app_theme.dart` → `2`
- `grep -c "hoverColor: Colors.transparent" lib/app/theme/app_theme.dart` → `2`
- `grep -c "focusColor: Colors.transparent" lib/app/theme/app_theme.dart` → `2`
- `grep -c "iconButtonTheme: IconButtonThemeData(" lib/app/theme/app_theme.dart` → `2`
- `grep -c "textButtonTheme: TextButtonThemeData(" lib/app/theme/app_theme.dart` → `2`
- `grep -c "filledButtonTheme: FilledButtonThemeData(" lib/app/theme/app_theme.dart` → `2`
- `grep -c "switchTheme: SwitchThemeData(" lib/app/theme/app_theme.dart` → `2`
- `grep -c "overlayColor: Colors.transparent" lib/app/theme/app_theme.dart` → `4` (2 in `elevatedButtonTheme`, 2 in `outlinedButtonTheme`)

## Don't touch

- `lib/features/explore/presentation/screens/explore_screen.dart:1051`, `lib/features/explore/presentation/screens/watchlist_screen.dart:336`, `lib/features/marketplace/presentation/screens/marketplace_feed_screen.dart:525`, and `lib/features/scanner/presentation/widgets/queue_item_card.dart:570` — those `highlightColor` arguments belong to `Shimmer.fromColors` loading skeletons, not tap effects.
- `lib/shared/widgets/bouncing_button.dart` and `lib/shared/widgets/interactive_card.dart` — these are TugTog's custom tactile widgets and already avoid Material ripples.
- Individual screen files using `IconButton`, `TextButton`, `ElevatedButton`, `FilledButton`, `Switch`, `InkWell`, or `ListTile` — fixing them in `AppTheme` covers the entire app in one place.
- `lib/core/theme/app_colors.dart` — no color token changes are needed.
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that Material ripples and press/hover/focus overlays are now stripped globally and on all used Material component themes in both light and dark mode, so tapping buttons, icons, list rows, and toggles feels consistent with TugTog's custom press feedback. Open the Explore filter sheet and tap the "INCLUDE SOLD LISTINGS" switch or any nearby icon/text button to see the cleaner tap behavior.
