import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/services/discogs_queue_service.dart';

void main() {
  group('DiscogsQueueService Throttling Tests', () {
    late DiscogsQueueService service;

    setUp(() {
      service = DiscogsQueueService.instance;
    });

    tearDown(() {
      service.dispose();
    });

    test('Isolate queues and throttles lookups to 1.5s intervals', () async {
      await service.initialize();

      final List<DiscogsSearchResponse> results = [];
      final completer = Completer<void>();

      final subscription = service.results.listen((response) {
        results.add(response);
        if (results.length == 3) {
          completer.complete();
        }
      });

      // Send 3 requests in rapid succession
      service.searchBarcode('mock_1');
      service.searchBarcode('mock_2');
      service.searchBarcode('mock_3');

      // Wait for all 3 results to return
      await completer.future.timeout(const Duration(seconds: 10));
      await subscription.cancel();

      expect(results.length, equals(3));
      expect(results[0].barcode, equals('mock_1'));
      expect(results[1].barcode, equals('mock_2'));
      expect(results[2].barcode, equals('mock_3'));

      // Calculate time differences
      final diff1 = results[1].timestamp.difference(results[0].timestamp);
      final diff2 = results[2].timestamp.difference(results[1].timestamp);

      // Verify each request is delayed by at least 1.5 seconds (allowing ~100ms for isolate overhead/jitter)
      expect(diff1.inMilliseconds, greaterThanOrEqualTo(1400));
      expect(diff2.inMilliseconds, greaterThanOrEqualTo(1400));
    });
  });
}
