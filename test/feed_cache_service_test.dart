import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tugtog/features/marketplace/data/feed_cache_service.dart';

void main() {
  group('FeedCacheService Tests', () {
    late Directory tempDir;

    setUp(() async {
      // Create a clean temporary directory for Hive files in each test run
      tempDir = await Directory.systemTemp.createTemp('hive_test_dir');
      Hive.init(tempDir.path);
    });

    tearDown(() async {
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'can open cache box, write, and retrieve cached lists correctly',
      () async {
        final cacheService = FeedCacheService();
        await cacheService.init();

        final mockListings = [
          {
            'id': 'listing-1',
            'title': 'Nevermind',
            'artist': 'Nirvana',
            'price_cents': 45000,
          },
          {
            'id': 'listing-2',
            'title': 'Thriller',
            'artist': 'Michael Jackson',
            'price_cents': 35000,
          },
        ];

        final mockStaffPicks = [
          {
            'id': 'listing-3',
            'title': 'Abbey Road',
            'artist': 'The Beatles',
            'price_cents': 60000,
          },
        ];

        // Initially should return empty lists
        expect(cacheService.getCachedListings(), isEmpty);
        expect(cacheService.getCachedStaffPicks(), isEmpty);

        // Write to cache
        await cacheService.cacheListings(mockListings);
        await cacheService.cacheStaffPicks(mockStaffPicks);

        // Read from cache
        final retrievedListings = cacheService.getCachedListings();
        final retrievedStaffPicks = cacheService.getCachedStaffPicks();

        expect(retrievedListings.length, 2);
        expect(retrievedListings[0]['title'], 'Nevermind');
        expect(retrievedListings[1]['artist'], 'Michael Jackson');

        expect(retrievedStaffPicks.length, 1);
        expect(retrievedStaffPicks[0]['title'], 'Abbey Road');
      },
    );
  });
}
