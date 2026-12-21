# Fix: Phone numbers appear and are typed as raw runs of digits

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/format-phone-numbers
- **Needs new dependency**: `mask_text_input_formatter` (provides `MaskTextInputFormatter` with `MaskAutoCompletionType.eager` spacing and `maskText` / `unmaskText` helpers for TugTog's single-country Philippine mobile numbers)

## Why

A phone number shown or typed as one long run of digits (`09171234567`) is hard to scan and easy to mistype. In TugTog, buyers and sellers enter their mobile number during checkout and profile editing, and buyers read their Lalamove rider's phone number on the shipped order screen — all currently unformatted. Grouping digits with spaces (`0917 123 4567` or `+63 917 123 4567`) while typing and on display makes numbers easier to verify while still validating and sending raw digits to Supabase and Lalamove.

## Where

Every affected location across `lib/`, quoted verbatim:

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:201-205 — current
        setState(() {
          if (phone.isNotEmpty) {
            _phoneController.text = phone;
          }
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:499-501 — current
            'region': _selectedRegion,
            'phone': _phoneController.text.trim(),
            'latitude': _latitude,
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:860-880 — current
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: _buildInputDecoration(
                      labelText: 'MOBILE PHONE NUMBER',
                      hintText: 'e.g. 09171234567',
                      isDark: isDark,
                      theme: theme,
                      prefixIcon: const Icon(LucideIcons.phone, size: 18),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Phone number is required for delivery';
                      }
                      final phoneRegex = RegExp(r'^(?:\+639|09)\d{9}$');
                      if (!phoneRegex.hasMatch(val.trim())) {
                        return 'Enter valid PH number (09xxxxxxxx or +639xxxxxxxx)';
                      }
                      return null;
                    },
                  ),
```

```dart
// lib/features/profile/presentation/screens/edit_profile_screen.dart:103-105 — current
      _fullNameController.text = data['full_name'] as String? ?? '';
      _bioController.text = data['bio'] as String? ?? '';
      _phoneController.text = data['phone'] as String? ?? '';
```

```dart
// lib/features/profile/presentation/screens/edit_profile_screen.dart:301-310 — current
    try {
      final phone = _phoneController.text.trim();

      // Enforce Philippine mobile phone validation for Lalamove validation
      final phoneRegex = RegExp(r'^(?:\+639|09)\d{9}$');
      if (phone.isNotEmpty && !phoneRegex.hasMatch(phone)) {
        throw Exception(
          'Please enter a valid Philippine mobile number (e.g. 09171234567 or +639171234567)',
        );
      }
```

```dart
// lib/features/profile/presentation/screens/edit_profile_screen.dart:512-532 — current
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: _buildInputDecoration(
                            labelText: 'MOBILE PHONE NUMBER',
                            hintText: 'e.g. 09171234567',
                            isDark: isDark,
                            theme: theme,
                            prefixIcon: const Icon(LucideIcons.phone, size: 18),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Phone number is required for Lalamove';
                            }
                            final phoneRegex = RegExp(r'^(?:\+639|09)\d{9}$');
                            if (!phoneRegex.hasMatch(val.trim())) {
                              return 'Enter valid PH number (09xxxxxxxx or +639xxxxxxxx)';
                            }
                            return null;
                          },
                        ),
```

```dart
// lib/features/orders/presentation/widgets/phase_shipped.dart:80-85 — current
                if (order['shipping_driver_phone'] != null &&
                    order['shipping_driver_phone'].toString().isNotEmpty)
                  Text(
                    'Contact: ${order['shipping_driver_phone']}',
                    style: const TextStyle(fontSize: 12),
                  ),
```

## The fix

TugTog is a single-country (Philippines) marketplace with no country picker, so per the article use `mask_text_input_formatter` with `MaskAutoCompletionType.eager` (which inserts spaces as the user types, not one digit late) and a small `String` extension with `maskPhoneNumber` and `unmaskPhoneNumber`:

```dart
// lib/core/utils/phone_number_formatter.dart — target
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';

/// Creates an eager Philippine mobile phone input formatter (`0917 123 4567`).
///
/// Give each text field its own instance so typing in one screen never
/// interferes with another field's internal formatter state.
MaskTextInputFormatter createPhoneNumberInputFormatter() {
  return MaskTextInputFormatter(
    mask: '#### ### ####',
    filter: {'#': RegExp(r'[0-9]')},
    type: MaskAutoCompletionType.eager,
  );
}

final _intlPhPhoneFormatter = MaskTextInputFormatter(
  mask: '+## ### ### ####',
  filter: {'#': RegExp(r'[0-9]')},
  type: MaskAutoCompletionType.eager,
);

final _localPhPhoneFormatter = createPhoneNumberInputFormatter();

extension PhoneNumberStringX on String {
  /// Formats a raw Philippine phone number for display (`0917 123 4567` or
  /// `+63 917 123 4567`).
  String get maskPhoneNumber {
    final trimmed = trim();
    if (trimmed.isEmpty) return '';
    final formatter = trimmed.startsWith('+63') || trimmed.startsWith('639')
        ? _intlPhPhoneFormatter
        : _localPhPhoneFormatter;
    return formatter.maskText(trimmed);
  }

  /// Strips formatting spaces and returns the raw value (`09171234567` or
  /// `+639171234567`) for validation and backend requests.
  String get unmaskPhoneNumber {
    final trimmed = trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('+63')) {
      return '+${_intlPhPhoneFormatter.unmaskText(trimmed)}';
    }
    if (trimmed.startsWith('639')) {
      return _intlPhPhoneFormatter.unmaskText(trimmed);
    }
    return _localPhPhoneFormatter.unmaskText(trimmed);
  }
}
```

Then across the three UI files:

- In `CheckoutScreen` and `EditProfileScreen`:
  - Hold a `final _phoneInputFormatter = createPhoneNumberInputFormatter();` on the `State` class.
  - Format backend values when populating `_phoneController.text` using `.maskPhoneNumber`.
  - Pass `inputFormatters: [_phoneInputFormatter]` to the `TextFormField`.
  - Update `hintText` to `'e.g. 0917 123 4567'`.
  - Validate and send `.unmaskPhoneNumber` so backend validation (`RegExp(r'^(?:\+639|09)\d{9}$')`) and API payloads stay raw digits.
- In `PhaseShipped`:
  - Render `order['shipping_driver_phone'].toString().maskPhoneNumber`.

`lib/core/utils/` already holds utility helpers (currently `lib/core/utils/device_performance.dart`). Place the new helper alongside it at `lib/core/utils/phone_number_formatter.dart`.

## Steps

1. Add the `mask_text_input_formatter` dependency by running:

   ```bash
   flutter pub add mask_text_input_formatter
   ```

2. Create `lib/core/utils/phone_number_formatter.dart` with the exact contents below:

   ```dart
   import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';

   /// Creates an eager Philippine mobile phone input formatter (`0917 123 4567`).
   ///
   /// Give each text field its own instance so typing in one screen never
   /// interferes with another field's internal formatter state.
   MaskTextInputFormatter createPhoneNumberInputFormatter() {
     return MaskTextInputFormatter(
       mask: '#### ### ####',
       filter: {'#': RegExp(r'[0-9]')},
       type: MaskAutoCompletionType.eager,
     );
   }

   final _intlPhPhoneFormatter = MaskTextInputFormatter(
     mask: '+## ### ### ####',
     filter: {'#': RegExp(r'[0-9]')},
     type: MaskAutoCompletionType.eager,
   );

   final _localPhPhoneFormatter = createPhoneNumberInputFormatter();

   extension PhoneNumberStringX on String {
     /// Formats a raw Philippine phone number for display (`0917 123 4567` or
     /// `+63 917 123 4567`).
     String get maskPhoneNumber {
       final trimmed = trim();
       if (trimmed.isEmpty) return '';
       final formatter = trimmed.startsWith('+63') || trimmed.startsWith('639')
           ? _intlPhPhoneFormatter
           : _localPhPhoneFormatter;
       return formatter.maskText(trimmed);
     }

     /// Strips formatting spaces and returns the raw value (`09171234567` or
     /// `+639171234567`) for validation and backend requests.
     String get unmaskPhoneNumber {
       final trimmed = trim();
       if (trimmed.isEmpty) return '';
       if (trimmed.startsWith('+63')) {
         return '+${_intlPhPhoneFormatter.unmaskText(trimmed)}';
       }
       if (trimmed.startsWith('639')) {
         return _intlPhPhoneFormatter.unmaskText(trimmed);
       }
       return _localPhPhoneFormatter.unmaskText(trimmed);
     }
   }
   ```

3. Edit `lib/features/checkout/presentation/screens/checkout_screen.dart`:

   - Add the import after `import 'package:tugtog/core/navigation/app_routes.dart';`:

     ```dart
     import 'package:tugtog/core/navigation/app_routes.dart';
     import 'package:tugtog/core/utils/phone_number_formatter.dart';
     import 'package:tugtog/shared/widgets/bouncing_button.dart';
     ```

   - Add `_phoneInputFormatter` right below `_phoneController`:

     ```dart
       final _phoneController = TextEditingController();
       final _phoneInputFormatter = createPhoneNumberInputFormatter();
     ```

   - Replace lines 202-204 so the loaded phone number is formatted:

     ```dart
               if (phone.isNotEmpty) {
                 _phoneController.text = phone.maskPhoneNumber;
               }
     ```

   - Replace line 500 so the backend receives the raw unformatted phone number:

     ```dart
                 'region': _selectedRegion,
                 'phone': _phoneController.text.unmaskPhoneNumber,
                 'latitude': _latitude,
     ```

   - Replace the phone `TextFormField` (lines 860-880):

     ```dart
                       TextFormField(
                         controller: _phoneController,
                         keyboardType: TextInputType.phone,
                         inputFormatters: [_phoneInputFormatter],
                         decoration: _buildInputDecoration(
                           labelText: 'MOBILE PHONE NUMBER',
                           hintText: 'e.g. 0917 123 4567',
                           isDark: isDark,
                           theme: theme,
                           prefixIcon: const Icon(LucideIcons.phone, size: 18),
                         ),
                         validator: (val) {
                           final rawPhone = (val ?? '').unmaskPhoneNumber;
                           if (rawPhone.isEmpty) {
                             return 'Phone number is required for delivery';
                           }
                           final phoneRegex = RegExp(r'^(?:\+639|09)\d{9}$');
                           if (!phoneRegex.hasMatch(rawPhone)) {
                             return 'Enter valid PH number (09xxxxxxxx or +639xxxxxxxx)';
                           }
                           return null;
                         },
                       ),
     ```

4. Edit `lib/features/profile/presentation/screens/edit_profile_screen.dart`:

   - Add the import after `import 'package:tugtog/core/theme/app_colors.dart';`:

     ```dart
     import 'package:tugtog/core/theme/app_colors.dart';
     import 'package:tugtog/core/utils/phone_number_formatter.dart';
     import 'package:tugtog/shared/widgets/bouncing_button.dart';
     ```

   - Add `_phoneInputFormatter` right below `_phoneController`:

     ```dart
       final _phoneController = TextEditingController();
       final _phoneInputFormatter = createPhoneNumberInputFormatter();
     ```

   - Replace line 105 so the loaded phone number is formatted:

     ```dart
           _fullNameController.text = data['full_name'] as String? ?? '';
           _bioController.text = data['bio'] as String? ?? '';
           _phoneController.text = (data['phone'] as String? ?? '').maskPhoneNumber;
     ```

   - Replace line 302 so validation and saving use the raw unformatted phone number:

     ```dart
           final phone = _phoneController.text.unmaskPhoneNumber;
     ```

   - Replace the phone `TextFormField` (lines 512-532):

     ```dart
                             TextFormField(
                               controller: _phoneController,
                               keyboardType: TextInputType.phone,
                               inputFormatters: [_phoneInputFormatter],
                               decoration: _buildInputDecoration(
                                 labelText: 'MOBILE PHONE NUMBER',
                                 hintText: 'e.g. 0917 123 4567',
                                 isDark: isDark,
                                 theme: theme,
                                 prefixIcon: const Icon(LucideIcons.phone, size: 18),
                               ),
                               validator: (val) {
                                 final rawPhone = (val ?? '').unmaskPhoneNumber;
                                 if (rawPhone.isEmpty) {
                                   return 'Phone number is required for Lalamove';
                                 }
                                 final phoneRegex = RegExp(r'^(?:\+639|09)\d{9}$');
                                 if (!phoneRegex.hasMatch(rawPhone)) {
                                   return 'Enter valid PH number (09xxxxxxxx or +639xxxxxxxx)';
                                 }
                                 return null;
                               },
                             ),
     ```

5. Edit `lib/features/orders/presentation/widgets/phase_shipped.dart`:

   - Add the import after `import 'package:tugtog/core/theme/app_colors.dart';`:

     ```dart
     import 'package:tugtog/core/theme/app_colors.dart';
     import 'package:tugtog/core/utils/phone_number_formatter.dart';
     import 'package:tugtog/shared/widgets/bouncing_button.dart';
     ```

   - Replace lines 80-85 so the rider's contact number renders formatted:

     ```dart
                     if (order['shipping_driver_phone'] != null &&
                         order['shipping_driver_phone'].toString().isNotEmpty)
                       Text(
                         'Contact: ${order['shipping_driver_phone'].toString().maskPhoneNumber}',
                         style: const TextStyle(fontSize: 12),
                       ),
     ```

## Check it

Run static analysis:

- `dart analyze` exits clean (0 errors, 0 warnings).

Run these file-scoped checks (each scoped to one modified file):

- `grep -c "MaskAutoCompletionType.eager" lib/core/utils/phone_number_formatter.dart` → `2`
- `grep -c "maskPhoneNumber" lib/core/utils/phone_number_formatter.dart` → `1`
- `grep -c "unmaskPhoneNumber" lib/core/utils/phone_number_formatter.dart` → `1`
- `grep -c "inputFormatters: \[_phoneInputFormatter\]" lib/features/checkout/presentation/screens/checkout_screen.dart` → `1`
- `grep -c "maskPhoneNumber" lib/features/checkout/presentation/screens/checkout_screen.dart` → `1`
- `grep -c "unmaskPhoneNumber" lib/features/checkout/presentation/screens/checkout_screen.dart` → `2`
- `grep -c "09171234567" lib/features/checkout/presentation/screens/checkout_screen.dart` → `0`
- `grep -c "inputFormatters: \[_phoneInputFormatter\]" lib/features/profile/presentation/screens/edit_profile_screen.dart` → `1`
- `grep -c "maskPhoneNumber" lib/features/profile/presentation/screens/edit_profile_screen.dart` → `1`
- `grep -c "unmaskPhoneNumber" lib/features/profile/presentation/screens/edit_profile_screen.dart` → `2`
- `grep -c "hintText: 'e.g. 09171234567'" lib/features/profile/presentation/screens/edit_profile_screen.dart` → `0`
- `grep -c "maskPhoneNumber" lib/features/orders/presentation/widgets/phase_shipped.dart` → `1`

## Don't touch

- `lib/features/chat/data/chat_repository.dart`: contains an anti-leakage regex filter that blocks users from sending phone numbers in chat; it does not display or format phone numbers.
- `test/edit_profile_test.dart`: line 60 currently asserts the unformatted string `find.text('09171234567')`. Do not edit tests as part of this plan; flag it to the developer so they know to update that expectation to `'0917 123 4567'` when running `flutter test`.
- No new dependencies other than `mask_text_input_formatter` declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that phone numbers now space out automatically as users type and display grouped on checkout, edit profile, and shipped order screens while still sending raw digits to the backend. Point them to the **Edit Profile** screen (or **Checkout** screen) to see the mobile number field format `0917 123 4567` as they type, and remind them that `test/edit_profile_test.dart:60` will need its expected text updated from `'09171234567'` to `'0917 123 4567'`.
