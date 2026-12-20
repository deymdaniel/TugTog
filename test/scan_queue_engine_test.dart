import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/features/scanner/domain/scan_defaults.dart';
import 'package:tugtog/features/scanner/domain/scan_queue_item.dart';
import 'package:tugtog/features/scanner/presentation/controllers/scan_queue_engine.dart';

class MockMetadataService {
  Future<Map<String, dynamic>?> searchRelease(String barcode) async {
    return {
      'title': 'Test Album',
      'artist': 'Test Artist',
      'cover_image': 'https://example.com/cover.jpg',
      'format': ['Vinyl', 'LP'],
    };
  }
}

void main() {
  group('ScanQueueItem Domain Model', () {
    test('serialization toMap and fromMap works correctly', () {
      const item = ScanQueueItem(
        id: 'item_123',
        barcode: '501234567890',
        mediaType: 'Vinyl',
        quantity: 2,
        price: 750.0,
        conditionGrade: 'VG+',
        isPlayTested: true,
        customImages: ['/path/to/img1.jpg'],
        metadata: {'title': 'Abbey Road', 'artist': 'The Beatles'},
      );

      final map = item.toMap();
      expect(map['id'], 'item_123');
      expect(map['barcode'], '501234567890');
      expect(map['quantity'], 2);
      expect(map['price'], 750.0);

      final restored = ScanQueueItem.fromMap(map);
      expect(restored.id, item.id);
      expect(restored.barcode, item.barcode);
      expect(restored.quantity, item.quantity);
      expect(restored.price, item.price);
      expect(restored.title, 'Abbey Road');
      expect(restored.artist, 'The Beatles');
    });

    test('copyWith creates modified clone', () {
      const item = ScanQueueItem(
        id: 'item_1',
        barcode: '123',
        quantity: 1,
        price: 500.0,
      );

      final updated = item.copyWith(quantity: 3, price: 600.0);
      expect(updated.id, 'item_1');
      expect(updated.quantity, 3);
      expect(updated.price, 600.0);
    });
  });

  group('ScanQueueEngine Deep Module', () {
    late ScanQueueEngine engine;

    setUp(() {
      engine = ScanQueueEngine();
      engine.debounceWindow = const Duration(milliseconds: 100);
      engine.updateDefaults(
        ScanDefaults(
          price: '500',
          condition: 'VG+',
          gradingMethod: 'Visual Grade Only',
        ),
      );
    });

    test('debounces identical barcode scanned within window', () async {
      final first = await engine.handleBarcodeScanned('11111');
      final second = await engine.handleBarcodeScanned('11111');

      expect(first, isTrue);
      expect(second, isFalse); // Debounced
      expect(engine.queuedItems.length, 1);
    });

    test(
      'auto-groups duplicate barcode after debounce window expires',
      () async {
        await engine.handleBarcodeScanned('22222');

        // Wait for debounce window to pass
        await Future<void>.delayed(const Duration(milliseconds: 150));

        await engine.handleBarcodeScanned('22222');

        expect(engine.queuedItems.length, 1);
        expect(engine.queuedItems.first.quantity, 2);
        expect(engine.totalCopyQuantity, 2);
      },
    );

    test('splits grouped copies into separate queue items', () async {
      await engine.handleBarcodeScanned('33333');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await engine.handleBarcodeScanned('33333');

      expect(engine.queuedItems.first.quantity, 2);
      final itemId = engine.queuedItems.first.id;

      final splitSuccess = engine.splitGroupQuantity(itemId);
      expect(splitSuccess, isTrue);
      expect(engine.queuedItems.length, 2);
      expect(engine.queuedItems[0].quantity, 1);
      expect(engine.queuedItems[1].quantity, 1);
      expect(engine.totalCopyQuantity, 2);
    });

    test('executes atomic batch price and condition updates', () async {
      await engine.handleBarcodeScanned('AAAA');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await engine.handleBarcodeScanned('BBBB');

      final ids = engine.queuedItems.map((i) => i.id).toList();
      for (final id in ids) {
        engine.toggleSelection(id);
      }

      expect(engine.selectedItemIds.length, 2);

      engine.updateBatchPrice(999.0);
      engine.updateBatchCondition('Mint');
      engine.updateBatchTestingTag(true);

      for (final item in engine.queuedItems) {
        expect(item.price, 999.0);
        expect(item.conditionGrade, 'Mint');
        expect(item.isPlayTested, isTrue);
      }
    });

    test('deletes selected items in batch', () async {
      await engine.handleBarcodeScanned('XXXX');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await engine.handleBarcodeScanned('YYYY');

      expect(engine.queuedItems.length, 2);
      final targetId = engine.queuedItems.first.id;
      engine.toggleSelection(targetId);

      engine.deleteSelected();
      expect(engine.queuedItems.length, 1);
      expect(engine.queuedItems.first.id, isNot(targetId));
      expect(engine.selectedItemIds.isEmpty, isTrue);
    });
  });
}
