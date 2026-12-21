# Fix: Text cursor and selection highlight use Material defaults instead of TugTog purple
> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/selection-color
- **Needs new dependency**: none

## Why

When users type, move the cursor, or select text across TugTog's 13 screens and sheets with text inputs (40 input lines total, including search, chat, listing creation, checkout, profile editing, and auth), `MaterialApp` falls back to its default selection highlight, cursor, and handle colors. Adding `textSelectionTheme` to both `AppTheme.lightTheme` and `AppTheme.darkTheme` styles all of them with TugTog's brand purple (`AppColors.primary` / `AppColors.darkPrimary`, `0xFF8B5CF6`) — at 0.3 alpha behind text for readability and full color for the cursor and selection handles.

## Where

Every affected theme definition in the app (neither `textSelectionTheme` nor any per-widget `cursorColor` / `selectionColor` / `selectionHandleColor` exists anywhere in `lib/`):

```dart
// lib/app/theme/app_theme.dart:115-120 — current (inside AppTheme.lightTheme)
        focusedBorder: _buildInputBorder(AppColors.border),
        errorBorder: _buildInputBorder(AppColors.error),
        focusedErrorBorder: _buildInputBorder(AppColors.error),
      ),
      pageTransitionsTheme: _pageTransitionsTheme,
      textTheme: const TextTheme(
```

```dart
// lib/app/theme/app_theme.dart:229-234 — current (inside AppTheme.darkTheme)
        focusedBorder: _buildInputBorder(AppColors.darkBorder),
        errorBorder: _buildInputBorder(AppColors.error),
        focusedErrorBorder: _buildInputBorder(AppColors.error),
      ),
      pageTransitionsTheme: _pageTransitionsTheme,
      textTheme: const TextTheme(
```

## The fix

Add `textSelectionTheme` to both `ThemeData` builders in `lib/app/theme/app_theme.dart`, matching the article's pattern and TugTog's color tokens (`AppColors.primary` and `AppColors.darkPrimary`, both `Color(0xFF8B5CF6)`). `withValues(alpha: ...)` matches how `lib/core/theme/app_colors.dart` already derives translucent colors (lines 42–43, 54–55). Do not mark `TextSelectionThemeData` as `const` because `withValues(alpha: 0.3)` is not a compile-time constant.

```dart
// target — inside AppTheme.lightTheme
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: AppColors.primary.withValues(alpha: 0.3),
        selectionHandleColor: AppColors.primary,
        cursorColor: AppColors.primary,
      ),
```

```dart
// target — inside AppTheme.darkTheme
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: AppColors.darkPrimary.withValues(alpha: 0.3),
        selectionHandleColor: AppColors.darkPrimary,
        cursorColor: AppColors.darkPrimary,
      ),
```

## Steps

1. In `lib/app/theme/app_theme.dart`, inside `AppTheme.lightTheme` (immediately after `inputDecorationTheme` and before `pageTransitionsTheme: _pageTransitionsTheme,` around line 119), replace:

   ```dart
        focusedBorder: _buildInputBorder(AppColors.border),
        errorBorder: _buildInputBorder(AppColors.error),
        focusedErrorBorder: _buildInputBorder(AppColors.error),
      ),
      pageTransitionsTheme: _pageTransitionsTheme,
      textTheme: const TextTheme(
   ```

   with:

   ```dart
        focusedBorder: _buildInputBorder(AppColors.border),
        errorBorder: _buildInputBorder(AppColors.error),
        focusedErrorBorder: _buildInputBorder(AppColors.error),
      ),
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: AppColors.primary.withValues(alpha: 0.3),
        selectionHandleColor: AppColors.primary,
        cursorColor: AppColors.primary,
      ),
      pageTransitionsTheme: _pageTransitionsTheme,
      textTheme: const TextTheme(
   ```

2. In `lib/app/theme/app_theme.dart`, inside `AppTheme.darkTheme` (immediately after `inputDecorationTheme` and before `pageTransitionsTheme: _pageTransitionsTheme,` around line 233), replace:

   ```dart
        focusedBorder: _buildInputBorder(AppColors.darkBorder),
        errorBorder: _buildInputBorder(AppColors.error),
        focusedErrorBorder: _buildInputBorder(AppColors.error),
      ),
      pageTransitionsTheme: _pageTransitionsTheme,
      textTheme: const TextTheme(
   ```

   with:

   ```dart
        focusedBorder: _buildInputBorder(AppColors.darkBorder),
        errorBorder: _buildInputBorder(AppColors.error),
        focusedErrorBorder: _buildInputBorder(AppColors.error),
      ),
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: AppColors.darkPrimary.withValues(alpha: 0.3),
        selectionHandleColor: AppColors.darkPrimary,
        cursorColor: AppColors.darkPrimary,
      ),
      pageTransitionsTheme: _pageTransitionsTheme,
      textTheme: const TextTheme(
   ```

## Check it

- `dart analyze` exits clean (no errors, warnings, or infos).
- `grep -c "textSelectionTheme: TextSelectionThemeData(" lib/app/theme/app_theme.dart` → `2`
- `grep -c "selectionColor: AppColors.primary.withValues(alpha: 0.3)," lib/app/theme/app_theme.dart` → `1`
- `grep -c "selectionColor: AppColors.darkPrimary.withValues(alpha: 0.3)," lib/app/theme/app_theme.dart` → `1`
- `grep -c "selectionHandleColor: AppColors.primary," lib/app/theme/app_theme.dart` → `1`
- `grep -c "selectionHandleColor: AppColors.darkPrimary," lib/app/theme/app_theme.dart` → `1`
- `grep -c "cursorColor: AppColors.primary," lib/app/theme/app_theme.dart` → `1`
- `grep -c "cursorColor: AppColors.darkPrimary," lib/app/theme/app_theme.dart` → `1`

## Don't touch

- `lib/core/theme/app_colors.dart` — `AppColors.primary` and `AppColors.darkPrimary` already define TugTog's brand purple (`0xFF8B5CF6`).
- `lib/app/app.dart` — already wires `AppTheme.lightTheme` and `AppTheme.darkTheme` into `MaterialApp`.
- Individual text input widgets across the 13 screens/sheets (such as `lib/features/explore/presentation/screens/explore_screen.dart` and `lib/features/chat/presentation/screens/chat_room_screen.dart`) — they inherit `textSelectionTheme` automatically from `ThemeData`.
- `lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart` — only sets `IconThemeData`, not `ThemeData`.
- No new dependencies.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at either location in "Where" does not match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching anything in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer that typing cursors, selection handles, and text highlights now use TugTog's purple accent in both light and dark modes (with a translucent 30% highlight behind text so it stays readable). Suggest opening the Explore search bar or any chat message field and selecting a few words to see it.
