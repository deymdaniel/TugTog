# Fix: Keyboard action key doesn't advance between form fields or submit forms

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/text-input-action
- **Needs new dependency**: none

## Why

On TugTog's checkout, edit profile, listing creation, and scan defaults forms, none of the single-line text fields specify `textInputAction`. Pressing the keyboard's action key closes the keyboard instead of moving to the next field or submitting the form, forcing users to tap every field manually. Setting `TextInputAction.next` on non-last single-line fields and `TextInputAction.done` (with `onFieldSubmitted` wired to the form's submit handler on end-of-form fields) lets users move through and submit forms directly from the keyboard, matching the existing pattern in `auth_bottom_sheet.dart` and `forgot_password_sheet.dart`.

## Where

19 single-line text fields across 4 multi-field forms are missing `textInputAction` (multiline fields are exempt because their default return key inserts a newline):

### 1. Checkout shipping address (`lib/features/checkout/presentation/screens/checkout_screen.dart` — 5 fields)

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:798 — current
TextFormField(
  controller: _streetController,
  decoration: _buildInputDecoration(
    labelText: 'STREET NAME, BUILDING, HOUSE NO.',
    hintText: 'e.g. 123 Chino Roces Avenue',
    isDark: isDark,
    theme: theme,
    prefixIcon: const Icon(LucideIcons.home, size: 18),
  ),
  validator: (val) => val == null || val.trim().isEmpty
      ? 'Address is required'
      : null,
),
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:816 — current
TextFormField(
  controller: _cityController,
  decoration: _buildInputDecoration(
    labelText: 'CITY / MUNICIPALITY',
    isDark: isDark,
    theme: theme,
  ),
  validator: (val) => val == null || val.trim().isEmpty
      ? 'City is required'
      : null,
),
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:830 — current
TextFormField(
  controller: _provinceController,
  decoration: _buildInputDecoration(
    labelText: 'PROVINCE',
    isDark: isDark,
    theme: theme,
  ),
  validator: (val) => val == null || val.trim().isEmpty
      ? 'Province is required'
      : null,
),
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:846 — current
TextFormField(
  controller: _postalCodeController,
  keyboardType: TextInputType.number,
  decoration: _buildInputDecoration(
    labelText: 'POSTAL CODE / ZIP',
    isDark: isDark,
    theme: theme,
  ),
  validator: (val) => val == null || val.trim().isEmpty
      ? 'ZIP Code is required'
      : null,
),
```

```dart
// lib/features/checkout/presentation/screens/checkout_screen.dart:860 — current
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

### 2. Edit profile (`lib/features/profile/presentation/screens/edit_profile_screen.dart` — 7 single-line fields)

```dart
// lib/features/profile/presentation/screens/edit_profile_screen.dart:484 — current
TextFormField(
  controller: _fullNameController,
  decoration: _buildInputDecoration(
    labelText: 'FULL NAME',
    isDark: isDark,
    theme: theme,
    prefixIcon: const Icon(LucideIcons.user, size: 18),
  ),
  validator: (val) => val == null || val.trim().isEmpty
      ? 'Full name is required'
      : null,
),
```

```dart
// lib/features/profile/presentation/screens/edit_profile_screen.dart:512 — current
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
// lib/features/profile/presentation/screens/edit_profile_screen.dart:547 — current
TextFormField(
  controller: _searchAddressController,
  onChanged: _onAddressChanged,
  decoration: _buildInputDecoration(
    labelText: 'SEARCH ADDRESS',
    hintText:
        'Type your subdivision, building, or street...',
    isDark: isDark,
    theme: theme,
    prefixIcon: const Icon(
      LucideIcons.search,
      size: 18,
    ),
    suffixIcon: _isSearchingAddress
        ? const Padding(
            padding: EdgeInsets.all(12.0),
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
              ),
            ),
          )
        : null,
  ),
),
```

```dart
// lib/features/profile/presentation/screens/edit_profile_screen.dart:618 — current
TextFormField(
  controller: _streetController,
  decoration: _buildInputDecoration(
    labelText: 'STREET ADDRESS / HOUSE NO.',
    isDark: isDark,
    theme: theme,
    prefixIcon: const Icon(LucideIcons.home, size: 18),
  ),
  validator: (val) => val == null || val.trim().isEmpty
      ? 'Street address is required'
      : null,
),
```

```dart
// lib/features/profile/presentation/screens/edit_profile_screen.dart:634 — current
TextFormField(
  controller: _cityController,
  decoration: _buildInputDecoration(
    labelText: 'CITY',
    isDark: isDark,
    theme: theme,
  ),
  validator: (val) =>
      val == null || val.trim().isEmpty
      ? 'City is required'
      : null,
),
```

```dart
// lib/features/profile/presentation/screens/edit_profile_screen.dart:649 — current
TextFormField(
  controller: _provinceController,
  decoration: _buildInputDecoration(
    labelText: 'PROVINCE',
    isDark: isDark,
    theme: theme,
  ),
  validator: (val) =>
      val == null || val.trim().isEmpty
      ? 'Province is required'
      : null,
),
```

```dart
// lib/features/profile/presentation/screens/edit_profile_screen.dart:668 — current
TextFormField(
  controller: _postalCodeController,
  keyboardType: TextInputType.number,
  decoration: _buildInputDecoration(
    labelText: 'ZIP CODE',
    isDark: isDark,
    theme: theme,
  ),
  validator: (val) =>
      val == null || val.trim().isEmpty
      ? 'ZIP Code is required'
      : null,
),
```

### 3. Listing form (`lib/features/listings/presentation/screens/listing_form_screen.dart` — 5 single-line fields + shared helper)

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:614 — current
  Widget _buildSleekTextField({
    required TextEditingController controller,
    required bool isDark,
    required String labelText,
    String? hintText,
    String? prefixText,
    bool isNumber = false,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: isNumber
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
```

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:931 — current
                    // Title Input
                    _buildSleekTextField(
                      controller: _titleController,
                      isDark: isDark,
                      labelText: 'ALBUM TITLE',
                      hintText: 'e.g. Hybrid Theory',
                      validator: (val) => val == null || val.trim().isEmpty
                          ? 'Title is required'
                          : null,
                    ),
```

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:943 — current
                    // Artist Input
                    _buildSleekTextField(
                      controller: _artistController,
                      isDark: isDark,
                      labelText: 'ARTIST',
                      hintText: 'e.g. Linkin Park',
                      validator: (val) => val == null || val.trim().isEmpty
                          ? 'Artist is required'
                          : null,
                    ),
```

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:955 — current
                    // Year Input
                    _buildSleekTextField(
                      controller: _yearController,
                      isDark: isDark,
                      isNumber: true,
                      labelText: 'RELEASE YEAR',
                      hintText: 'e.g. 2000',
                    ),
```

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:1087 — current
                                        TextField(
                                          controller: _tagController,
                                          focusNode: _tagFocusNode,
                                          onChanged: _onTagChanged,
                                          onSubmitted: (val) =>
                                              _onTagChanged('$val,'),
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                          ),
```

```dart
// lib/features/listings/presentation/screens/listing_form_screen.dart:1199 — current
                    // Price Input
                    _buildSleekTextField(
                      controller: _priceController,
                      isDark: isDark,
                      isNumber: true,
                      labelText: 'PRICE (PHP)',
                      prefixText: '₱ ',
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Price is required';
                        }
                        final price = double.tryParse(val);
                        if (price == null || price <= 0) {
                          return 'Enter a valid price';
                        }
                        return null;
                      },
                    ),
```

### 4. Scan defaults configurator (`lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` — 2 single-line fields)

```dart
// lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart:233 — current
                        child: TextFormField(
                          controller: _priceController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
```

```dart
// lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart:634 — current
                                      TextField(
                                        controller: _tagsController,
                                        focusNode: _tagsFocusNode,
                                        onChanged: _onTagChanged,
                                        onSubmitted: (val) =>
                                            _onTagChanged('$val,'),
                                        decoration: const InputDecoration(
```

## The fix

Match the article and TugTog's existing exemplars (`lib/shared/widgets/auth_bottom_sheet.dart` and `lib/shared/widgets/forgot_password_sheet.dart`):

- Set `textInputAction: TextInputAction.next` on every non-last single-line field so Flutter automatically advances focus to the next field without needing custom `FocusNode`s.
- Set `textInputAction: TextInputAction.done` on the last single-line field of each form:
  - In `checkout_screen.dart`, wire `onFieldSubmitted: (_) => _proceedToPayment()` on the mobile phone field.
  - In `edit_profile_screen.dart`, wire `onFieldSubmitted: (_) => _saveProfile()` on the ZIP code field.
  - In `listing_form_screen.dart`, keep `onSubmitted: (val) => _onTagChanged('$val,')` on the tag chip input and set `textInputAction: TextInputAction.done`; set `textInputAction: TextInputAction.done` on the price field without triggering `_saveListing()` because Goldmine condition grade and additional notes follow below it.
  - In `scan_defaults_configurator.dart`, keep `onSubmitted: (val) => _onTagChanged('$val,')` on the tag chip input and set `textInputAction: TextInputAction.done` so pressing the action key still adds the tag instead of prematurely popping the sheet.
- Leave multiline fields (`_bioController` `maxLines: 3`, `_notesController` `maxLines: 4`, `_notesController` `maxLines: 2`) untouched so they keep Flutter's default `TextInputAction.newline`.
- Do not add `onEditingComplete`, which would override Flutter's default focus-advance / keyboard-close behavior.

Exemplar from `lib/shared/widgets/auth_bottom_sheet.dart:324-331`:

```dart
TextFormField(
  controller: _otpController,
  keyboardType: TextInputType.number,
  style: const TextStyle(fontSize: 14, letterSpacing: 4.0),
  maxLength: 6,
  textInputAction: TextInputAction.done,
  autofillHints: const [AutofillHints.oneTimeCode],
  onFieldSubmitted: (_) => _handleVerifyEmail(),
```

## Steps

### Step 1: Update `lib/features/checkout/presentation/screens/checkout_screen.dart`

Add `textInputAction: TextInputAction.next` to `_streetController`, `_cityController`, `_provinceController`, and `_postalCodeController`. Add `textInputAction: TextInputAction.done` and `onFieldSubmitted: (_) => _proceedToPayment()` to `_phoneController`.

Replace:

```dart
                  TextFormField(
                    controller: _streetController,
                    decoration: _buildInputDecoration(
                      labelText: 'STREET NAME, BUILDING, HOUSE NO.',
                      hintText: 'e.g. 123 Chino Roces Avenue',
                      isDark: isDark,
                      theme: theme,
                      prefixIcon: const Icon(LucideIcons.home, size: 18),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? 'Address is required'
                        : null,
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _cityController,
                          decoration: _buildInputDecoration(
                            labelText: 'CITY / MUNICIPALITY',
                            isDark: isDark,
                            theme: theme,
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'City is required'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _provinceController,
                          decoration: _buildInputDecoration(
                            labelText: 'PROVINCE',
                            isDark: isDark,
                            theme: theme,
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'Province is required'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _postalCodeController,
                    keyboardType: TextInputType.number,
                    decoration: _buildInputDecoration(
                      labelText: 'POSTAL CODE / ZIP',
                      isDark: isDark,
                      theme: theme,
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? 'ZIP Code is required'
                        : null,
                  ),
                  const SizedBox(height: 12),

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

With:

```dart
                  TextFormField(
                    controller: _streetController,
                    textInputAction: TextInputAction.next,
                    decoration: _buildInputDecoration(
                      labelText: 'STREET NAME, BUILDING, HOUSE NO.',
                      hintText: 'e.g. 123 Chino Roces Avenue',
                      isDark: isDark,
                      theme: theme,
                      prefixIcon: const Icon(LucideIcons.home, size: 18),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? 'Address is required'
                        : null,
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _cityController,
                          textInputAction: TextInputAction.next,
                          decoration: _buildInputDecoration(
                            labelText: 'CITY / MUNICIPALITY',
                            isDark: isDark,
                            theme: theme,
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'City is required'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _provinceController,
                          textInputAction: TextInputAction.next,
                          decoration: _buildInputDecoration(
                            labelText: 'PROVINCE',
                            isDark: isDark,
                            theme: theme,
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'Province is required'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _postalCodeController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    decoration: _buildInputDecoration(
                      labelText: 'POSTAL CODE / ZIP',
                      isDark: isDark,
                      theme: theme,
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? 'ZIP Code is required'
                        : null,
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _proceedToPayment(),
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

### Step 2: Update `lib/features/profile/presentation/screens/edit_profile_screen.dart`

Add `textInputAction: TextInputAction.next` to `_fullNameController`, `_phoneController`, `_searchAddressController`, `_streetController`, `_cityController`, and `_provinceController`. Add `textInputAction: TextInputAction.done` and `onFieldSubmitted: (_) => _saveProfile()` to `_postalCodeController`. Leave `_bioController` (`maxLines: 3`) unchanged.

Make these edits:

1. Full name field (line 484):
```dart
                        TextFormField(
                          controller: _fullNameController,
                          textInputAction: TextInputAction.next,
                          decoration: _buildInputDecoration(
```

2. Phone field (line 512):
```dart
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          decoration: _buildInputDecoration(
```

3. Address search field (line 547):
```dart
                        TextFormField(
                          controller: _searchAddressController,
                          textInputAction: TextInputAction.next,
                          onChanged: _onAddressChanged,
                          decoration: _buildInputDecoration(
```

4. Street, city, province, and ZIP fields (lines 618–681):
Replace:
```dart
                        TextFormField(
                          controller: _streetController,
                          decoration: _buildInputDecoration(
                            labelText: 'STREET ADDRESS / HOUSE NO.',
                            isDark: isDark,
                            theme: theme,
                            prefixIcon: const Icon(LucideIcons.home, size: 18),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'Street address is required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _cityController,
                                decoration: _buildInputDecoration(
                                  labelText: 'CITY',
                                  isDark: isDark,
                                  theme: theme,
                                ),
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                    ? 'City is required'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _provinceController,
                                decoration: _buildInputDecoration(
                                  labelText: 'PROVINCE',
                                  isDark: isDark,
                                  theme: theme,
                                ),
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                    ? 'Province is required'
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _postalCodeController,
                                keyboardType: TextInputType.number,
                                decoration: _buildInputDecoration(
                                  labelText: 'ZIP CODE',
                                  isDark: isDark,
                                  theme: theme,
                                ),
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                    ? 'ZIP Code is required'
                                    : null,
                              ),
                            ),
                          ],
                        ),
```
With:
```dart
                        TextFormField(
                          controller: _streetController,
                          textInputAction: TextInputAction.next,
                          decoration: _buildInputDecoration(
                            labelText: 'STREET ADDRESS / HOUSE NO.',
                            isDark: isDark,
                            theme: theme,
                            prefixIcon: const Icon(LucideIcons.home, size: 18),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'Street address is required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _cityController,
                                textInputAction: TextInputAction.next,
                                decoration: _buildInputDecoration(
                                  labelText: 'CITY',
                                  isDark: isDark,
                                  theme: theme,
                                ),
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                    ? 'City is required'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _provinceController,
                                textInputAction: TextInputAction.next,
                                decoration: _buildInputDecoration(
                                  labelText: 'PROVINCE',
                                  isDark: isDark,
                                  theme: theme,
                                ),
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                    ? 'Province is required'
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _postalCodeController,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _saveProfile(),
                                decoration: _buildInputDecoration(
                                  labelText: 'ZIP CODE',
                                  isDark: isDark,
                                  theme: theme,
                                ),
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                    ? 'ZIP Code is required'
                                    : null,
                              ),
                            ),
                          ],
                        ),
```

### Step 3: Update `lib/features/listings/presentation/screens/listing_form_screen.dart`

Add optional `textInputAction` and `onFieldSubmitted` parameters to `_buildSleekTextField`, pass them through to `TextFormField`, set `TextInputAction.next` on Title, Artist, and Year, set `TextInputAction.done` on the tag chip `TextField` (keeping its existing `onSubmitted`), and set `TextInputAction.done` on Price. Leave Notes (`maxLines: 4`) without `textInputAction` so it keeps `TextInputAction.newline`.

1. Update `_buildSleekTextField` (lines 614–630):
Replace:
```dart
  Widget _buildSleekTextField({
    required TextEditingController controller,
    required bool isDark,
    required String labelText,
    String? hintText,
    String? prefixText,
    bool isNumber = false,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: isNumber
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
```
With:
```dart
  Widget _buildSleekTextField({
    required TextEditingController controller,
    required bool isDark,
    required String labelText,
    String? hintText,
    String? prefixText,
    bool isNumber = false,
    int maxLines = 1,
    TextInputAction? textInputAction,
    ValueChanged<String>? onFieldSubmitted,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: isNumber
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
```

2. Update Title, Artist, and Year call sites (lines 930–962):
Replace:
```dart
                    // Title Input
                    _buildSleekTextField(
                      controller: _titleController,
                      isDark: isDark,
                      labelText: 'ALBUM TITLE',
                      hintText: 'e.g. Hybrid Theory',
                      validator: (val) => val == null || val.trim().isEmpty
                          ? 'Title is required'
                          : null,
                    ),
                    const SizedBox(height: 16),

                    // Artist Input
                    _buildSleekTextField(
                      controller: _artistController,
                      isDark: isDark,
                      labelText: 'ARTIST',
                      hintText: 'e.g. Linkin Park',
                      validator: (val) => val == null || val.trim().isEmpty
                          ? 'Artist is required'
                          : null,
                    ),
                    const SizedBox(height: 16),

                    // Year Input
                    _buildSleekTextField(
                      controller: _yearController,
                      isDark: isDark,
                      isNumber: true,
                      labelText: 'RELEASE YEAR',
                      hintText: 'e.g. 2000',
                    ),
```
With:
```dart
                    // Title Input
                    _buildSleekTextField(
                      controller: _titleController,
                      isDark: isDark,
                      labelText: 'ALBUM TITLE',
                      hintText: 'e.g. Hybrid Theory',
                      textInputAction: TextInputAction.next,
                      validator: (val) => val == null || val.trim().isEmpty
                          ? 'Title is required'
                          : null,
                    ),
                    const SizedBox(height: 16),

                    // Artist Input
                    _buildSleekTextField(
                      controller: _artistController,
                      isDark: isDark,
                      labelText: 'ARTIST',
                      hintText: 'e.g. Linkin Park',
                      textInputAction: TextInputAction.next,
                      validator: (val) => val == null || val.trim().isEmpty
                          ? 'Artist is required'
                          : null,
                    ),
                    const SizedBox(height: 16),

                    // Year Input
                    _buildSleekTextField(
                      controller: _yearController,
                      isDark: isDark,
                      isNumber: true,
                      labelText: 'RELEASE YEAR',
                      hintText: 'e.g. 2000',
                      textInputAction: TextInputAction.next,
                    ),
```

3. Update the tag chip `TextField` (lines 1087–1092):
Replace:
```dart
                                        TextField(
                                          controller: _tagController,
                                          focusNode: _tagFocusNode,
                                          onChanged: _onTagChanged,
                                          onSubmitted: (val) =>
                                              _onTagChanged('$val,'),
```
With:
```dart
                                        TextField(
                                          controller: _tagController,
                                          focusNode: _tagFocusNode,
                                          textInputAction: TextInputAction.done,
                                          onChanged: _onTagChanged,
                                          onSubmitted: (val) =>
                                              _onTagChanged('$val,'),
```

4. Update Price call site (lines 1198–1205):
Replace:
```dart
                    // Price Input
                    _buildSleekTextField(
                      controller: _priceController,
                      isDark: isDark,
                      isNumber: true,
                      labelText: 'PRICE (PHP)',
                      prefixText: '₱ ',
```
With:
```dart
                    // Price Input
                    _buildSleekTextField(
                      controller: _priceController,
                      isDark: isDark,
                      isNumber: true,
                      labelText: 'PRICE (PHP)',
                      prefixText: '₱ ',
                      textInputAction: TextInputAction.done,
```

### Step 4: Update `lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart`

Set `TextInputAction.next` on `_priceController` and `TextInputAction.done` on `_tagsController` (keeping its existing `onSubmitted: (val) => _onTagChanged('$val,')`). Leave `_notesController` (`maxLines: 2`) untouched.

1. Price field (lines 233–237):
Replace:
```dart
                        child: TextFormField(
                          controller: _priceController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
```
With:
```dart
                        child: TextFormField(
                          controller: _priceController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
```

2. Tags field (lines 634–639):
Replace:
```dart
                                      TextField(
                                        controller: _tagsController,
                                        focusNode: _tagsFocusNode,
                                        onChanged: _onTagChanged,
                                        onSubmitted: (val) =>
                                            _onTagChanged('$val,'),
```
With:
```dart
                                      TextField(
                                        controller: _tagsController,
                                        focusNode: _tagsFocusNode,
                                        textInputAction: TextInputAction.done,
                                        onChanged: _onTagChanged,
                                        onSubmitted: (val) =>
                                            _onTagChanged('$val,'),
```

## Check it

- `dart analyze` exits clean.
- `grep -c "textInputAction:" lib/features/checkout/presentation/screens/checkout_screen.dart` → `5`
- `grep -c "onFieldSubmitted: (_) => _proceedToPayment()" lib/features/checkout/presentation/screens/checkout_screen.dart` → `1`
- `grep -c "textInputAction:" lib/features/profile/presentation/screens/edit_profile_screen.dart` → `7`
- `grep -c "onFieldSubmitted: (_) => _saveProfile()" lib/features/profile/presentation/screens/edit_profile_screen.dart` → `1`
- `grep -c "textInputAction:" lib/features/listings/presentation/screens/listing_form_screen.dart` → `6` (1 pass-through inside `_buildSleekTextField` + 4 single-line call sites + 1 tag `TextField`)
- `grep -c "textInputAction:" lib/features/scanner/presentation/widgets/scan_defaults_configurator.dart` → `2`

## Don't touch

- `lib/shared/widgets/auth_bottom_sheet.dart` and `lib/shared/widgets/forgot_password_sheet.dart` — already set `textInputAction` and `onFieldSubmitted` properly.
- Multiline fields: `_bioController` (`edit_profile_screen.dart:497`, `maxLines: 3`), `_notesController` (`listing_form_screen.dart:1417`, `maxLines: 4`), and `_notesController` (`scan_defaults_configurator.dart:677`, `maxLines: 2`) — exempt so return inserts a newline.
- Single-field screens/sheets (`chat_room_screen.dart`, `offer_dialog_sheet.dart`, `explore_screen.dart`, `saved_searches_sheet.dart`, `dispute_bottom_sheet.dart`, `scan_listing_screen.dart`, `price_input_sheet.dart`) — out of scope for this multi-field form rule.
- Do not add `onEditingComplete` to any field (it overrides Flutter's default focus/close behavior).
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that all four multi-field forms now let users step between single-line fields using the keyboard's Next button and submit directly with Done on the checkout and edit profile screens, while multiline fields still insert new lines. Suggest opening Edit Profile or Checkout and tabbing through the address fields with the keyboard action key to see it in action.
