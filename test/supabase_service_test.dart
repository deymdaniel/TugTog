import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/core/services/supabase_service.dart';

void main() {
  test(
    'SupabaseService listingUpdates stream receives and broadcasts updates correctly',
    () async {
      final service = SupabaseService.instance;

      final updatedData = {
        'id': 'listing-123',
        'title': 'Optimized Record Title',
        'artist': 'Reactive Artist',
        'price_cents': 99900,
      };

      // Expect the broadcast stream to emit our data
      expect(service.listingUpdates, emits(updatedData));

      // Trigger notification
      service.notifyListingUpdated(updatedData);
    },
  );

  test(
    'SupabaseService navigationTabTaps stream receives and broadcasts indices correctly',
    () async {
      final service = SupabaseService.instance;
      const testIndex = 3;

      // Expect the broadcast stream to emit the index
      expect(service.navigationTabTaps, emits(testIndex));

      // Trigger notification
      service.notifyNavigationTabTapped(testIndex);
    },
  );

  test(
    'prioritization test: combining API tags first truncates defaults, prepending them preserves them',
    () {
      final service = SupabaseService.instance;
      final apiTags = [
        'Pop',
        'Electronic',
        'Rock',
        'Jazz',
        'Classical',
        'Hip Hop',
        'Blues',
        'Folk',
        'Metal',
      ]; // 9 tags
      final defaults = ['Special Tag'];

      // 1. API first scenario (current bug):
      final combinedWrong = [...apiTags, ...defaults];
      final normalizedWrong = service.normalizeGenres(combinedWrong);
      final limitedWrong = normalizedWrong.length > 8
          ? normalizedWrong.sublist(0, 8)
          : normalizedWrong;

      // The default tag gets cut off because it was appended last and exceeded the 8-tag limit
      expect(limitedWrong.contains('Special Tag'), isFalse);

      // 2. Prioritized defaults first scenario (fix):
      final combinedCorrect = [...defaults, ...apiTags];
      final normalizedCorrect = service.normalizeGenres(combinedCorrect);
      final limitedCorrect = normalizedCorrect.length > 8
          ? normalizedCorrect.sublist(0, 8)
          : normalizedCorrect;

      // The default tag is preserved at index 0 because it was prepended
      expect(limitedCorrect.contains('Special Tag'), isTrue);
      expect(limitedCorrect.indexOf('Special Tag'), equals(0));
      expect(limitedCorrect.length, equals(8));
    },
  );
}
