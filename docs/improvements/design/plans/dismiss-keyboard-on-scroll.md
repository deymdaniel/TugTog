# Fix: Scrolling forms, search, and sheets leaves the keyboard covering the screen

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/dismiss-keyboard-on-scroll
- **Needs new dependency**: none

## Why

When a user finishes typing in a search bar, barcode field, offer form, auth sheet, or pre-scan defaults sheet and drags to see what is below, the on-screen keyboard stays open and covers the bottom half of the screen. Setting `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag` on those scrollables treats the drag as "I'm done typing" and smoothly slides the keyboard away. Chat message scrolling is intentionally excluded so users can scroll back to read older messages while composing a reply.

## Where

All 7 affected scrollables in `lib/`:

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:1184 — current
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        child: Column(
```

*(Note: the sticky search `TextField` at `explore_screen.dart:866` sits above this feed when `showHomepage` is true. The search results `CustomScrollView` at line 1024 already sets `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag`.)*

```dart
// lib/features/explore/presentation/widgets/saved_searches_sheet.dart:67 — current
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(context).viewInsets.bottom + 32,
              ),
```

```dart
// lib/features/chat/presentation/widgets/offer_dialog_sheet.dart:53 — current
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:1628 — current
                  child: CustomScrollView(
                    controller: scrollController,
                    physics: const ClampingScrollPhysics(),
                    slivers: [
```

```dart
// lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart:179 — current
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
```

```dart
// lib/shared/widgets/auth_bottom_sheet.dart:258 — current
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Form(
          key: _formKey,
```

```dart
// lib/shared/widgets/forgot_password_sheet.dart:169 — current
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Form(
          key: _formKey,
```

## The fix

Add `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,` to each scrollable that encloses a text field so scrolling immediately unfocuses the active field and dismisses the keyboard:

```dart
// target
SingleChildScrollView(
  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
  // ...existing arguments unchanged
)
```

For `CustomScrollView`:

```dart
// target
CustomScrollView(
  controller: scrollController,
  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
  physics: const ClampingScrollPhysics(),
  // ...existing arguments unchanged
)
```

Match how this codebase already writes this property; imitate `lib/features/checkout/presentation/screens/checkout_screen.dart:604-606`:

```dart
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
```

## Steps

1. In `lib/features/explore/presentation/screens/explore_screen.dart` around line 1184 (inside `_buildInitialFeed`), add `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,` to the `SingleChildScrollView`:

```dart
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        child: Column(
```

2. In `lib/features/explore/presentation/widgets/saved_searches_sheet.dart` around line 67, add `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,` to the `SingleChildScrollView`:

```dart
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(context).viewInsets.bottom + 32,
              ),
```

3. In `lib/features/chat/presentation/widgets/offer_dialog_sheet.dart` around line 53, add `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,` to the `SingleChildScrollView`:

```dart
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Form(
          key: _formKey,
          child: Column(
```

4. In `lib/features/scanner/presentation/screens/scan_listing_screen.dart` around line 1628, add `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,` to the `CustomScrollView`:

```dart
                  child: CustomScrollView(
                    controller: scrollController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const ClampingScrollPhysics(),
                    slivers: [
```

5. In `lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` around line 179, add `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,` to the `SingleChildScrollView`:

```dart
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
```

6. In `lib/shared/widgets/auth_bottom_sheet.dart` around line 258, add `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,` to the `SingleChildScrollView`:

```dart
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Form(
          key: _formKey,
```

7. In `lib/shared/widgets/forgot_password_sheet.dart` around line 169, add `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,` to the `SingleChildScrollView`:

```dart
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Form(
          key: _formKey,
```

## Check it

`dart analyze` exits clean.

Run each file-scoped check and confirm the exact count:

- `grep -c "ScrollViewKeyboardDismissBehavior.onDrag" lib/features/explore/presentation/screens/explore_screen.dart` → `2` (line 1027 existing + line 1185 added)
- `grep -c "ScrollViewKeyboardDismissBehavior.onDrag" lib/features/explore/presentation/widgets/saved_searches_sheet.dart` → `1`
- `grep -c "ScrollViewKeyboardDismissBehavior.onDrag" lib/features/chat/presentation/widgets/offer_dialog_sheet.dart` → `1`
- `grep -c "ScrollViewKeyboardDismissBehavior.onDrag" lib/features/scanner/presentation/screens/scan_listing_screen.dart` → `1`
- `grep -c "ScrollViewKeyboardDismissBehavior.onDrag" lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` → `1`
- `grep -c "ScrollViewKeyboardDismissBehavior.onDrag" lib/shared/widgets/auth_bottom_sheet.dart` → `1`
- `grep -c "ScrollViewKeyboardDismissBehavior.onDrag" lib/shared/widgets/forgot_password_sheet.dart` → `1`

## Don't touch

- `lib/features/chat/presentation/screens/chat_room_screen.dart` — chat message list (`ListView.builder` at line 373) must keep the default `manual` behavior so users can scroll up to read older messages without closing the keyboard mid-reply.
- `lib/features/checkout/presentation/screens/checkout_screen.dart` — already sets `ScrollViewKeyboardDismissBehavior.onDrag` at line 605.
- `lib/features/listings/presentation/screens/listing_form_screen.dart` — already sets `ScrollViewKeyboardDismissBehavior.onDrag` at line 813.
- `lib/features/profile/presentation/screens/edit_profile_screen.dart` — already sets `ScrollViewKeyboardDismissBehavior.onDrag` at line 475–476.
- `lib/features/explore/presentation/screens/explore_screen.dart:1024-1027` (search results `CustomScrollView`) — already sets `ScrollViewKeyboardDismissBehavior.onDrag`.
- Nested non-scrollable widgets (`NeverScrollableScrollPhysics`) such as `saved_searches_sheet.dart:153` (`ListView.builder`) and `explore_screen.dart:1054` (`GridView.builder`) — scrolling is handled by their outer scrollable.
- Horizontal chip strips such as `scan_defaults_configurator.dart:401` (`SingleChildScrollView` with `Axis.horizontal`).
- Non-scrollable bottom sheets (`lib/features/orders/presentation/widgets/dispute_bottom_sheet.dart` and `lib/features/scanner/presentation/widgets/price_input_sheet.dart`) — they have no enclosing scrollable.
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Scrolling on the Explore homepage feed while searching, in the Saved Searches sheet, in the Make an Offer sheet, in the manual barcode drawer on the Scan Listing screen, in Pre-Scan Defaults, and in the Sign In / Forgot Password sheets will now immediately dismiss the keyboard instead of leaving it covering half the screen. Open the Explore tab, tap the search bar to bring up the keyboard, and drag the feed to see it slide away cleanly.
