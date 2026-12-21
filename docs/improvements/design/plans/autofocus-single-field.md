# Fix: Single-field sheets make users tap the input before typing

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/autofocus-single-field
- **Needs new dependency**: none

## Why

When a sheet exists to collect one input — the 6-digit email verification code, the forgot-password email address, or a chat offer amount — there is nothing else competing for attention, yet users still have to tap the field before the keyboard appears. Opening the field already focused lets them type immediately and move on without an extra tap, and submitting the 6-digit verification code on the last digit removes the extra tap on the button while keeping the keyboard up if the code is wrong.

## Where

1. `lib/shared/widgets/auth_bottom_sheet.dart:324-332` — the email verification (OTP) step (`if (_showVerification)`) inside `AuthBottomSheet`:

```dart
// lib/shared/widgets/auth_bottom_sheet.dart:324-332 — current
                  TextFormField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontSize: 14, letterSpacing: 4.0),
                    maxLength: 6,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    onFieldSubmitted: (_) => _handleVerifyEmail(),
                    decoration: InputDecoration(
```

2. `lib/shared/widgets/forgot_password_sheet.dart:237-246` — the initial email step (`if (!_otpSent)`) inside `ForgotPasswordSheet`:

```dart
// lib/shared/widgets/forgot_password_sheet.dart:237-246 — current
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(fontSize: 14),
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    onFieldSubmitted: (_) {
                      _handleRequestOtp();
                    },
                    decoration: InputDecoration(
```

3. `lib/features/chat/presentation/widgets/offer_dialog_sheet.dart:123-131` — the offer amount input inside `OfferDialogSheet`:

```dart
// lib/features/chat/presentation/widgets/offer_dialog_sheet.dart:123-131 — current
              TextFormField(
                controller: _controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                decoration: InputDecoration(
```

## The fix

Set `autofocus: true` on each single-field input so the keyboard opens and the cursor is placed in the field as soon as the sheet (or single-field step) appears. Keep TugTog's existing `TextFormField` widgets — do not add `pinput` or any other package. On the 6-digit OTP field in `AuthBottomSheet`, also add `onChanged` to auto-submit via `_handleVerifyEmail()` once 6 digits are entered (and do not unfocus the field, so the keyboard stays open if verification fails). None of these three sheets wrap their body in a tap-outside-to-dismiss gesture, so keep it that way.

Match how this codebase already handles single-field sheets; imitate `lib/features/scanner/presentation/widgets/price_input_sheet.dart:59-67`:

```dart
// exemplar — lib/features/scanner/presentation/widgets/price_input_sheet.dart:59-67
            TextField(
              controller: _controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              autofocus: true,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
```

## Steps

1. Edit `lib/shared/widgets/auth_bottom_sheet.dart`: add `autofocus: true` and `onChanged` auto-submit to the 6-digit OTP `TextFormField` in the `if (_showVerification)` branch.

Replace:

```dart
                  TextFormField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontSize: 14, letterSpacing: 4.0),
                    maxLength: 6,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    onFieldSubmitted: (_) => _handleVerifyEmail(),
                    decoration: InputDecoration(
```

With:

```dart
                  TextFormField(
                    controller: _otpController,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontSize: 14, letterSpacing: 4.0),
                    maxLength: 6,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    onChanged: (val) {
                      if (val.trim().length == 6 && !_isLoadingAuth) {
                        _handleVerifyEmail();
                      }
                    },
                    onFieldSubmitted: (_) => _handleVerifyEmail(),
                    decoration: InputDecoration(
```

2. Edit `lib/shared/widgets/forgot_password_sheet.dart`: add `autofocus: true` to the email `TextFormField` in the `if (!_otpSent)` branch.

Replace:

```dart
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(fontSize: 14),
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    onFieldSubmitted: (_) {
                      _handleRequestOtp();
                    },
                    decoration: InputDecoration(
```

With:

```dart
                  TextFormField(
                    controller: _emailController,
                    autofocus: true,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(fontSize: 14),
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    onFieldSubmitted: (_) {
                      _handleRequestOtp();
                    },
                    decoration: InputDecoration(
```

3. Edit `lib/features/chat/presentation/widgets/offer_dialog_sheet.dart`: add `autofocus: true` to the offer amount `TextFormField`.

Replace:

```dart
              TextFormField(
                controller: _controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                decoration: InputDecoration(
```

With:

```dart
              TextFormField(
                controller: _controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                decoration: InputDecoration(
```

## Check it

- `dart analyze` exits clean.
- `grep -c "autofocus: true" lib/shared/widgets/auth_bottom_sheet.dart` → `1`
- `grep -c "if (val.trim().length == 6 && !_isLoadingAuth)" lib/shared/widgets/auth_bottom_sheet.dart` → `1`
- `grep -c "autofocus: true" lib/shared/widgets/forgot_password_sheet.dart` → `1`
- `grep -c "autofocus: true" lib/features/chat/presentation/widgets/offer_dialog_sheet.dart` → `1`

## Don't touch

- `lib/features/scanner/presentation/widgets/price_input_sheet.dart` — already has `autofocus: true` on line 64.
- `lib/shared/widgets/auth_bottom_sheet.dart` regular sign-in/sign-up branch (`else`, lines 438+) — multi-field form (2–4 inputs).
- `lib/shared/widgets/forgot_password_sheet.dart` reset branch (`_otpSent`, lines 291+) — multi-field form (6-digit code, new password, confirm password).
- `lib/features/orders/presentation/widgets/dispute_bottom_sheet.dart` — has competing `Gallery` and `Record` video choices alongside the reason field; opening the keyboard would cover them.
- `lib/features/explore/presentation/widgets/saved_searches_sheet.dart` — has a saved-searches list, `GENRES`/`KEYWORDS` tabs, and genre chips; the keyword field is hidden on the second tab.
- `lib/features/explore/presentation/screens/explore_screen.dart` — full marketplace browse screen; autofocusing would cover listings with the keyboard on tab open.
- `lib/features/chat/presentation/screens/chat_room_screen.dart` — message composer inside a conversation history screen.
- `lib/features/scanner/presentation/screens/scan_listing_screen.dart` — live camera scanner screen; manual barcode field sits inside a collapsible sheet.
- `lib/features/checkout/presentation/screens/checkout_screen.dart`, `lib/features/listings/presentation/screens/listing_form_screen.dart`, `lib/features/profile/presentation/screens/edit_profile_screen.dart`, `lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` — multi-field forms.
- No new dependencies (do not add `pinput`).
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, what's different in the app now and one place to open to see it. Not a list of files, the steps already have those.
