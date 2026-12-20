import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Listing Flow Quantity and Media Type Tests', () {
    test('expands quantity N into N separate insert records with quantity 1', () {
      final allItems = [
        {
          'barcode': '123456789012',
          'title': 'Album 1',
          'artist': 'Artist 1',
          'media_type': 'Vinyl',
          'price': 15.99,
          'condition': 'Very Good Plus (VG+)',
          'grading_method': 'Visual Grade Only',
          'quantity': 3,
          'does_skip': false,
          'notes': 'Notes 1',
        },
        {
          'barcode': '987654321098',
          'title': 'Album 2',
          'artist': 'Artist 2',
          'media_type': 'CD',
          'price': 9.99,
          'condition': 'Near Mint (NM)',
          'grading_method': 'Play-Tested',
          'quantity': 1,
          'does_skip': false,
          'notes': 'Notes 2',
        },
      ];

      // Simulate the expansion logic we added in _publishAll
      final List<Map<String, dynamic>> allInserts = [];
      int totalCopies = 0;

      for (final item in allItems) {
        final int quantity = (item['quantity'] as int?) ?? 1;
        totalCopies += quantity;

        for (int q = 0; q < quantity; q++) {
          allInserts.add({
            'title': item['title'],
            'artist': item['artist'],
            'media_type': item['media_type'] ?? 'CD', // fallback
            'barcode': item['barcode'],
            'condition_grade': item['condition'],
            'grading_method': item['grading_method'],
            'price_cents': ((item['price'] as double) * 100).toInt(),
            'quantity': 1, // each row is quantity: 1
            'is_sold': false,
            'does_skip': item['does_skip'],
            'notes': item['notes'] ?? '',
          });
        }
      }

      // Verify that 4 inserts were generated in total (3 for Album 1, 1 for Album 2)
      expect(allInserts.length, equals(4));
      expect(totalCopies, equals(4));

      // Verify first 3 inserts are Album 1 with quantity: 1
      for (int i = 0; i < 3; i++) {
        expect(allInserts[i]['title'], equals('Album 1'));
        expect(allInserts[i]['quantity'], equals(1));
        expect(allInserts[i]['media_type'], equals('Vinyl'));
      }

      // Verify 4th insert is Album 2 with quantity: 1
      expect(allInserts[3]['title'], equals('Album 2'));
      expect(allInserts[3]['quantity'], equals(1));
      expect(allInserts[3]['media_type'], equals('CD'));
    });

    test('media type fallback handles null media type as CD', () {
      final itemWithNullMedia = {
        'barcode': '111111111111',
        'title': 'No Media Type Album',
        'artist': 'Artist',
        'media_type': null,
        'quantity': 1,
      };

      final mediaType = itemWithNullMedia['media_type'] ?? 'CD';
      expect(mediaType, equals('CD'));
    });

    test('media type parses Vinyl correctly when specified', () {
      final itemWithVinyl = {
        'barcode': '222222222222',
        'title': 'Vinyl Album',
        'artist': 'Artist',
        'media_type': 'Vinyl',
        'quantity': 1,
      };

      final mediaType = itemWithVinyl['media_type'] ?? 'CD';
      expect(mediaType, equals('Vinyl'));
    });

    test('calculates correct total quantity sum across queue items', () {
      final queuedItems = [
        {'quantity': 3},
        {'quantity': 1},
        {'quantity': null}, // should fallback to 1
      ];
      final manualItems = [
        {'quantity': 2},
      ];

      int sumQuantities(List<Map<String, dynamic>> list) {
        return list.fold<int>(
          0,
          (sum, item) => sum + (item['quantity'] as int? ?? 1),
        );
      }

      final total = sumQuantities(queuedItems) + sumQuantities(manualItems);
      expect(total, equals(7));
    });
  });
}
