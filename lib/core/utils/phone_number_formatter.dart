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
