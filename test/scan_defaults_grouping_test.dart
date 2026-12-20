import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/features/scanner/domain/scan_defaults.dart';

void main() {
  group('ScanDefaults Multi-Copy Config Tests', () {
    test('ScanDefaults instantiates with default null values', () {
      final defaults = ScanDefaults();
      expect(defaults.groupDuplicates, isNull);
      expect(defaults.isEmpty, isTrue);
    });

    test(
      'ScanDefaults isEmpty returns false when groupDuplicates is set to false',
      () {
        final defaults = ScanDefaults(groupDuplicates: false);
        expect(defaults.groupDuplicates, isFalse);
        expect(defaults.isEmpty, isFalse);
      },
    );

    test(
      'ScanDefaults isEmpty returns true when groupDuplicates is set to true',
      () {
        final defaults = ScanDefaults(groupDuplicates: true);
        expect(defaults.groupDuplicates, isTrue);
        expect(defaults.isEmpty, isTrue);
      },
    );

    test('ScanDefaults copyWith copies groupDuplicates correctly', () {
      final defaults = ScanDefaults(groupDuplicates: true);
      final copied = defaults.copyWith(groupDuplicates: false);
      expect(copied.groupDuplicates, isFalse);
      expect(copied.isEmpty, isFalse);
    });

    test(
      'ScanDefaults copyWith preserves existing groupDuplicates if not specified',
      () {
        final defaults = ScanDefaults(groupDuplicates: false);
        final copied = defaults.copyWith(price: '500');
        expect(copied.groupDuplicates, isFalse);
        expect(copied.price, '500');
      },
    );
  });
}
