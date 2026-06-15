import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/services/supabase_service.dart';

void main() {
  test('SupabaseService listingUpdates stream receives and broadcasts updates correctly', () async {
    final service = SupabaseService.instance;

    final updatedData = {
      'id': 'listing-123',
      'title': 'Optimized Record Title',
      'artist': 'Reactive Artist',
      'price_cents': 99900,
    };

    // Expect the broadcast stream to emit our data
    expect(
      service.listingUpdates,
      emits(updatedData),
    );

    // Trigger notification
    service.notifyListingUpdated(updatedData);
  });

  test('SupabaseService navigationTabTaps stream receives and broadcasts indices correctly', () async {
    final service = SupabaseService.instance;
    const testIndex = 3;

    // Expect the broadcast stream to emit the index
    expect(
      service.navigationTabTaps,
      emits(testIndex),
    );

    // Trigger notification
    service.notifyNavigationTabTapped(testIndex);
  });
}
