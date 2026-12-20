import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/core/services/metadata_engine_service.dart';

void main() {
  group('Barcode Checksum Validation Tests', () {
    test('Valid EAN-13 barcodes should pass validation', () {
      // Valid EAN-13: 4006381333931
      expect(
        MetadataEngineService.isValidBarcodeChecksum('4006381333931'),
        isTrue,
      );
      // Valid EAN-13: 5013929100527
      expect(
        MetadataEngineService.isValidBarcodeChecksum('5013929100527'),
        isTrue,
      );
    });

    test('Valid UPC-A barcodes should pass validation', () {
      // Valid UPC-A: 036000291452
      expect(
        MetadataEngineService.isValidBarcodeChecksum('036000291452'),
        isTrue,
      );
      // Valid UPC-A: 094639625321 (the one mentioned in user request)
      expect(
        MetadataEngineService.isValidBarcodeChecksum('094639625321'),
        isTrue,
      );
    });

    test('Valid EAN-8 barcodes should pass validation', () {
      // Valid EAN-8: 90311017
      expect(MetadataEngineService.isValidBarcodeChecksum('90311017'), isTrue);
    });

    test('Valid GTIN-14 barcodes should pass validation', () {
      // Valid GTIN-14: 10012345678902
      expect(
        MetadataEngineService.isValidBarcodeChecksum('10012345678902'),
        isTrue,
      );
    });

    test('Invalid checksums should fail validation', () {
      // Incorrect check digits
      expect(
        MetadataEngineService.isValidBarcodeChecksum('4006381333930'),
        isFalse,
      ); // Last digit should be 1
      expect(
        MetadataEngineService.isValidBarcodeChecksum('036000291450'),
        isFalse,
      ); // Last digit should be 2
      expect(
        MetadataEngineService.isValidBarcodeChecksum('90311010'),
        isFalse,
      ); // Last digit should be 7
    });

    test('Incorrect lengths or garbage inputs should fail validation', () {
      expect(MetadataEngineService.isValidBarcodeChecksum(''), isFalse);
      expect(MetadataEngineService.isValidBarcodeChecksum('12345'), isFalse);
      expect(
        MetadataEngineService.isValidBarcodeChecksum('123456789012345'),
        isFalse,
      ); // 15 digits
      expect(MetadataEngineService.isValidBarcodeChecksum('abcdefg'), isFalse);
    });
  });

  group('Barcode Healing Tests', () {
    test('Heals 11-digit UPC-A missing its check digit', () {
      // 03600029145 -> should heal to 036000291452
      expect(
        MetadataEngineService.tryToHealOrValidateBarcode('03600029145'),
        equals('036000291452'),
      );
      // 09463962532 -> should heal to 094639625321
      expect(
        MetadataEngineService.tryToHealOrValidateBarcode('09463962532'),
        equals('094639625321'),
      );
    });

    test('Heals 12-digit EAN-13 missing its check digit', () {
      // 400638133393 -> should heal to 4006381333931
      expect(
        MetadataEngineService.tryToHealOrValidateBarcode('400638133393'),
        equals('4006381333931'),
      );
    });

    test('Heals 7-digit EAN-8 missing its check digit', () {
      // 9031101 -> should heal to 90311017
      expect(
        MetadataEngineService.tryToHealOrValidateBarcode('9031101'),
        equals('90311017'),
      );
    });

    test('Heals 13-digit GTIN-14 missing its check digit', () {
      // 1001234567890 -> should heal to 10012345678902
      expect(
        MetadataEngineService.tryToHealOrValidateBarcode('1001234567890'),
        equals('10012345678902'),
      );
    });

    test('Already valid complete barcodes should return unchanged', () {
      expect(
        MetadataEngineService.tryToHealOrValidateBarcode('094639625321'),
        equals('094639625321'),
      );
      expect(
        MetadataEngineService.tryToHealOrValidateBarcode('4006381333931'),
        equals('4006381333931'),
      );
    });

    test(
      'Complete garbage inputs or non-healable lengths should return null',
      () {
        expect(MetadataEngineService.tryToHealOrValidateBarcode('123'), isNull);
        expect(
          MetadataEngineService.tryToHealOrValidateBarcode('9999999999999999'),
          isNull,
        );
        expect(MetadataEngineService.tryToHealOrValidateBarcode('abc'), isNull);
      },
    );
  });
}
