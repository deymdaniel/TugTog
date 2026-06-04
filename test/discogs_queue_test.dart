import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/services/discogs_queue_service.dart';

class MockLocalStorage extends LocalStorage {
  @override
  Future<void> initialize() async {}
  @override
  Future<String?> accessToken() async => null;
  @override
  Future<void> removePersistedSession() async {}
  @override
  Future<void> persistSession(String session) async {}
  @override
  Future<bool> hasAccessToken() async => false;
}

void main() {
  group('DiscogsQueueService Throttling and Persistence Tests', () {
    late DiscogsQueueService service;
    late Directory tempDir;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('hive_tests');
      Hive.init(tempDir.path);
      SharedPreferences.setMockInitialValues({});
      try {
        Supabase.instance;
      } catch (_) {
        TestWidgetsFlutterBinding.ensureInitialized();
        await Supabase.initialize(
          url: 'http://localhost:54321',
          anonKey: 'dummy',
          authOptions: FlutterAuthClientOptions(
            localStorage: MockLocalStorage(),
          ),
        );
      }
      service = DiscogsQueueService.instance;
    });

    tearDown(() async {
      await service.dispose();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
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

    test('Leftover requests in Hive box are processed and cleared on initialize', () async {
      // 1. Manually open box and insert a pending request
      final box = await Hive.openBox<String>('discogs_queue');
      final request = DiscogsSearchRequest(
        id: 'mock_pending_id',
        barcode: 'mock_pending_barcode',
        accessToken: 'mock_test',
        supabaseUrl: 'http://127.0.0.1:54321',
      );
      await box.put(request.id, jsonEncode(request.toJson()));
      await box.close();

      // Ensure it is saved and box is closed
      expect(Hive.isBoxOpen('discogs_queue'), isFalse);

      // 2. Initialize service - this should load the pending request from Hive
      final List<DiscogsSearchResponse> results = [];
      final completer = Completer<void>();

      final subscription = service.results.listen((response) {
        results.add(response);
        completer.complete();
      });

      await service.initialize();

      // Wait for the pending request to be processed
      await completer.future.timeout(const Duration(seconds: 10));
      await subscription.cancel();

      // 3. Verify it was processed and returned correctly
      expect(results.length, equals(1));
      expect(results[0].id, equals('mock_pending_id'));
      expect(results[0].barcode, equals('mock_pending_barcode'));
      expect(results[0].success, isTrue);

      // 4. Verify the item has been deleted from Hive
      final reopenedBox = await Hive.openBox<String>('discogs_queue');
      expect(reopenedBox.containsKey('mock_pending_id'), isFalse);
      expect(reopenedBox.isEmpty, isTrue);
      await reopenedBox.close();
    });
  });
}
