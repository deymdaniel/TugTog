# Fix: Keyboard reopens after closing a modal when a text field was focused

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/unfocus-before-modal
- **Needs new dependency**: none

## Why

On screens where a text field can be focused (chat input, checkout notes, explore search, listing form, barcode scanner queue, auth and password reset sheets), opening a bottom sheet or dialog without unfocusing first hides the keyboard temporarily, then reopens it and refocuses the text field as soon as the modal closes. Calling `FocusManager.instance.primaryFocus?.unfocus();` right before opening the modal clears focus so the keyboard stays closed when the user is done with the modal. Use `FocusManager.instance.primaryFocus?.unfocus();` rather than `FocusScope.of(context).unfocus();` because `FocusScope.of(context)` looks for the nearest focus scope in the widget tree, while `FocusManager` holds the actually focused field.

## Where

Every affected modal opener in files that also contain a `TextField`, `TextFormField`, or `CupertinoTextField` (15 locations across 7 files):

```dart
// lib/features/chat/presentation/screens/chat_room_screen.dart:630-641 — current
  void _showOfferDialog(BuildContext context, int listingPriceCents) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => OfferDialogSheet(
        listingPriceCents: listingPriceCents,
        roomId: widget.room.id,
        onSendOfferOverride: widget.onSendOfferOverride,
      ),
    );
  }
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:228-242 — current
  void _showGlassDialog({
    required String title,
    required String message,
    required IconData icon,
    required Color iconColor,
    VoidCallback? onOkay,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      barrierDismissible: false,
      builder: (context) {
```

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:2030-2043 — current
  void _showSavedSearchesBottomSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (context) => SavedSearchesSheet(
        getSavedSearches: () => _savedSearches,
        parentGenres: _parentGenres,
        onAddSavedSearch: _addSavedSearch,
        onDeleteSavedSearch: _deleteSavedSearch,
      ),
    );
  }
```

```dart
// lib/features/explore/presentation/screens/explore_screen.dart:2045-2052 — current
  void _showFilterBottomSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (context) {
```

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:220-226 — current
  Future<void> _pickImage() async {
    final int remaining = 5 - _images.length;
    if (remaining <= 0) return;

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
```

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:303-308 — current
  void _showExpandedImage(dynamic img, Map<String, String> headers) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:587-596 — current
  void _editPrice(int index, String? initialPrice) {
    if (!_isPro) {
      _showPaywall();
      return;
    }
    HapticFeedback.selectionClick();
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:614-631 — current
  void _editCondition(int index, String? initialCondition) {
    if (!_isPro) {
      _showPaywall();
      return;
    }
    HapticFeedback.selectionClick();
    final grades = [
      'Mint (M)',
      'Near Mint (NM)',
      'Very Good Plus (VG+)',
      'Very Good (VG)',
      'Good (G)',
      'Fair (F)',
      'Poor (P)',
    ];
    showModalBottomSheet<dynamic>(
      context: context,
      backgroundColor: Colors.transparent,
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:728-733 — current
  void _batchEditPrice() {
    HapticFeedback.selectionClick();
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:753-766 — current
  void _batchEditCondition() {
    HapticFeedback.selectionClick();
    final grades = [
      'Mint (M)',
      'Near Mint (NM)',
      'Very Good Plus (VG+)',
      'Very Good (VG)',
      'Good (G)',
      'Fair (F)',
      'Poor (P)',
    ];
    showModalBottomSheet<dynamic>(
      context: context,
      backgroundColor: Colors.transparent,
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:980-986 — current
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final result = await showDialog<String>(
      context: context,
      builder: (context) {
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:1533-1548 — current
                          onTap: () async {
                            if (!_isPro) {
                              _showPaywall();
                              return;
                            }
                            _stopScanner();
                            final result =
                                await showModalBottomSheet<ScanDefaults>(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (context) =>
                                      ScanDefaultsConfigurator(
                                        initialDefaults: _scanDefaults,
                                      ),
                                );
```

```dart
// lib/features/scanner/presentation/screens/scan_listing_screen.dart:2620-2625 — current
  Future<void> _showDraftsSheet() {
    return showModalBottomSheet<dynamic>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
```

```dart
// lib/shared/widgets/auth_bottom_sheet.dart:18-26 — current
  static Future<void> show(
    BuildContext context, {
    VoidCallback? onSuccess,
    bool isSignUp = false,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
```

```dart
// lib/shared/widgets/forgot_password_sheet.dart:15-19 — current
  static Future<void> show(BuildContext context, {String? initialEmail}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
```

## The fix

Add `FocusManager.instance.primaryFocus?.unfocus();` immediately before every `showModalBottomSheet` and `showDialog` call listed above:

```dart
// target
FocusManager.instance.primaryFocus?.unfocus();
showModalBottomSheet<void>(...);
```

This matches the existing convention in `lib/app/app.dart:89`:

```dart
// lib/app/app.dart:88-91 — exemplar
        child: GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: child!,
        ),
```

Putting `FocusManager.instance.primaryFocus?.unfocus();` inside `AuthBottomSheet.show` and `ForgotPasswordSheet.show` also covers every caller of those helpers across the app (including `explore_screen.dart:627` and `explore_screen.dart:1338`).

## Steps

1. In `lib/features/chat/presentation/screens/chat_room_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showModalBottomSheet<void>(` in `_showOfferDialog`:

```dart
  void _showOfferDialog(BuildContext context, int listingPriceCents) {
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => OfferDialogSheet(
        listingPriceCents: listingPriceCents,
        roomId: widget.room.id,
        onSendOfferOverride: widget.onSendOfferOverride,
      ),
    );
  }
```

2. In `lib/features/checkout/presentation/screens/checkout_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showDialog<void>(` in `_showGlassDialog`:

```dart
  void _showGlassDialog({
    required String title,
    required String message,
    required IconData icon,
    required Color iconColor,
    VoidCallback? onOkay,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    FocusManager.instance.primaryFocus?.unfocus();
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      barrierDismissible: false,
      builder: (context) {
```

3. In `lib/features/explore/presentation/screens/explore_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showModalBottomSheet<void>(` in `_showSavedSearchesBottomSheet`:

```dart
  void _showSavedSearchesBottomSheet() {
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (context) => SavedSearchesSheet(
        getSavedSearches: () => _savedSearches,
        parentGenres: _parentGenres,
        onAddSavedSearch: _addSavedSearch,
        onDeleteSavedSearch: _deleteSavedSearch,
      ),
    );
  }
```

4. In `lib/features/explore/presentation/screens/explore_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showModalBottomSheet<void>(` in `_showFilterBottomSheet`:

```dart
  void _showFilterBottomSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (context) {
```

5. In `lib/features/listings/presentation/screens/listing_form_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showModalBottomSheet<String>(` in `_pickImage`:

```dart
  Future<void> _pickImage() async {
    final int remaining = 5 - _images.length;
    if (remaining <= 0) return;

    FocusManager.instance.primaryFocus?.unfocus();
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
```

6. In `lib/features/listings/presentation/screens/listing_form_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showDialog<void>(` in `_showExpandedImage`:

```dart
  void _showExpandedImage(dynamic img, Map<String, String> headers) {
    FocusManager.instance.primaryFocus?.unfocus();
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
```

7. In `lib/features/scanner/presentation/screens/scan_listing_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showModalBottomSheet<String>(` in `_editPrice`:

```dart
  void _editPrice(int index, String? initialPrice) {
    if (!_isPro) {
      _showPaywall();
      return;
    }
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
```

8. In `lib/features/scanner/presentation/screens/scan_listing_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showModalBottomSheet<dynamic>(` in `_editCondition`:

```dart
    final grades = [
      'Mint (M)',
      'Near Mint (NM)',
      'Very Good Plus (VG+)',
      'Very Good (VG)',
      'Good (G)',
      'Fair (F)',
      'Poor (P)',
    ];
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<dynamic>(
      context: context,
      backgroundColor: Colors.transparent,
```

9. In `lib/features/scanner/presentation/screens/scan_listing_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showModalBottomSheet<String>(` in `_batchEditPrice`:

```dart
  void _batchEditPrice() {
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
```

10. In `lib/features/scanner/presentation/screens/scan_listing_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showModalBottomSheet<dynamic>(` in `_batchEditCondition`:

```dart
  void _batchEditCondition() {
    HapticFeedback.selectionClick();
    final grades = [
      'Mint (M)',
      'Near Mint (NM)',
      'Very Good Plus (VG+)',
      'Very Good (VG)',
      'Good (G)',
      'Fair (F)',
      'Poor (P)',
    ];
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<dynamic>(
      context: context,
      backgroundColor: Colors.transparent,
```

11. In `lib/features/scanner/presentation/screens/scan_listing_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showDialog<String>(` in `_handleExitWarning`:

```dart
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    FocusManager.instance.primaryFocus?.unfocus();
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
```

12. In `lib/features/scanner/presentation/screens/scan_listing_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showModalBottomSheet<ScanDefaults>(` in the inline `onTap` callback that opens `ScanDefaultsConfigurator`:

```dart
                            _stopScanner();
                            FocusManager.instance.primaryFocus?.unfocus();
                            final result =
                                await showModalBottomSheet<ScanDefaults>(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (context) =>
                                      ScanDefaultsConfigurator(
                                        initialDefaults: _scanDefaults,
                                      ),
                                );
```

13. In `lib/features/scanner/presentation/screens/scan_listing_screen.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showModalBottomSheet<dynamic>(` in `_showDraftsSheet`:

```dart
  Future<void> _showDraftsSheet() {
    FocusManager.instance.primaryFocus?.unfocus();
    return showModalBottomSheet<dynamic>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
```

14. In `lib/shared/widgets/auth_bottom_sheet.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showModalBottomSheet(` in `AuthBottomSheet.show`:

```dart
  static Future<void> show(
    BuildContext context, {
    VoidCallback? onSuccess,
    bool isSignUp = false,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
```

15. In `lib/shared/widgets/forgot_password_sheet.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` immediately before `showModalBottomSheet(` in `ForgotPasswordSheet.show`:

```dart
  static Future<void> show(BuildContext context, {String? initialEmail}) {
    FocusManager.instance.primaryFocus?.unfocus();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
```

## Check it

- `dart analyze` exits clean.
- `grep -c "FocusManager.instance.primaryFocus?.unfocus();" lib/features/chat/presentation/screens/chat_room_screen.dart` → `1`
- `grep -c "FocusManager.instance.primaryFocus?.unfocus();" lib/features/checkout/presentation/screens/checkout_screen.dart` → `1`
- `grep -c "FocusManager.instance.primaryFocus?.unfocus();" lib/features/explore/presentation/screens/explore_screen.dart` → `2`
- `grep -c "FocusManager.instance.primaryFocus?.unfocus();" lib/features/listings/presentation/screens/listing_form_screen.dart` → `2`
- `grep -c "FocusManager.instance.primaryFocus?.unfocus();" lib/features/scanner/presentation/screens/scan_listing_screen.dart` → `7`
- `grep -c "FocusManager.instance.primaryFocus?.unfocus();" lib/shared/widgets/auth_bottom_sheet.dart` → `1`
- `grep -c "FocusManager.instance.primaryFocus?.unfocus();" lib/shared/widgets/forgot_password_sheet.dart` → `1`

## Don't touch

- `lib/app/app.dart` — already calls `FocusManager.instance.primaryFocus?.unfocus()` on global tap outside.
- `lib/features/listings/presentation/screens/item_details_screen.dart`, `lib/features/notifications/presentation/screens/notifications_screen.dart`, `lib/features/orders/presentation/widgets/phase_delivered.dart`, `lib/features/orders/presentation/widgets/phase_pending_payment.dart`, `lib/features/profile/presentation/screens/settings_screen.dart`, `lib/features/subscriptions/presentation/screens/premium_paywall_screen.dart` — these files open modals but contain no `TextField`, `TextFormField`, or `CupertinoTextField`.
- `lib/features/profile/presentation/screens/edit_profile_screen.dart` — contains text fields but opens no modals.
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Opening a bottom sheet or dialog while typing now dismisses the active text field first, so the keyboard stays closed after the modal closes instead of popping back up. Try typing in the Explore search bar and tapping the filter button to see it stay dismissed when you close the sheet.
