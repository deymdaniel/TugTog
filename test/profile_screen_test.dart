// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/features/profile/presentation/screens/profile_screen.dart';
import 'package:tugtog/core/services/supabase_service.dart';

class MockGotrueAsyncStorage extends GotrueAsyncStorage {
  const MockGotrueAsyncStorage();
  @override
  Future<String?> getItem({required String key}) async => null;
  @override
  Future<void> removeItem({required String key}) async {}
  @override
  Future<void> setItem({required String key, required String value}) async {}
}

void main() {
  setUpAll(() async {
    await Supabase.initialize(
      url: 'https://placeholder.supabase.co',
      anonKey: 'placeholder-anon-key',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        pkceAsyncStorage: MockGotrueAsyncStorage(),
      ),
    );
  });

  Map<String, dynamic> dummyProfile = {
    'username': 'TestCollector',
    'avatar_url': '',
    'bio': 'Vinyl fan from Manila.',
    'created_at': '2026-01-01T12:00:00Z',
  };

  Map<String, dynamic> dummyStats = {
    'avg_rating': 4.9,
    'transactions': 10,
    'likes': 25,
    'followers': 42,
    'following': 18,
  };

  testWidgets(
    'ProfileScreen renders user profile details, bio, and correct tabs for Self view',
    (WidgetTester tester) async {
      // Set a large screen size to prevent overflow in testing environment
      tester.view.physicalSize = const Size(1200, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      int activeCalls = 0;
      int salesCalls = 0;
      int purchasesCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfileScreen(
              userId: 'my-user-id',
              currentUserIdOverride: 'my-user-id',
              fetchProfileOverride: (userId) async => dummyProfile,
              fetchStatsOverride: (userId) async => dummyStats,
              reviewsCountOverride: (userId) async => 5,
              fetchFavoritesOverride: (userId) async => <String>{},
              fetchActiveListingsOverride: (userId, start, end) async {
                activeCalls++;
                return [];
              },
              fetchSalesOverride: (userId, start, end) async {
                salesCalls++;
                return [];
              },
              fetchPurchasesOverride: (userId, start, end) async {
                purchasesCalls++;
                return [];
              },
            ),
          ),
        ),
      );

      // Complete initial async builders
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify profile header data
      expect(find.text('TestCollector'), findsOneWidget);
      expect(find.text('Vinyl fan from Manila.'), findsOneWidget);
      expect(find.text('Member since Jan 2026'), findsOneWidget);
      expect(find.text('(5 reviews)'), findsOneWidget);

      // Verify stats
      expect(find.text('42'), findsOneWidget); // followers
      expect(find.text('18'), findsOneWidget); // following
      expect(find.text('25'), findsOneWidget); // likes

      // Verify self tabs (Listings, Sales, Purchases) are present in the UI
      expect(find.text('Listings'), findsOneWidget);
      expect(find.text('Sales'), findsOneWidget);
      expect(find.text('Purchases'), findsOneWidget);

      // Initial load should only query the active tab (Listings)
      expect(activeCalls, 1);
      expect(salesCalls, 0);
      expect(purchasesCalls, 0);
    },
  );

  testWidgets('ProfileScreen lazy loads tabs on selection', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    int activeCalls = 0;
    int salesCalls = 0;
    int purchasesCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileScreen(
            userId: 'my-user-id',
            currentUserIdOverride: 'my-user-id',
            fetchProfileOverride: (userId) async => dummyProfile,
            fetchStatsOverride: (userId) async => dummyStats,
            reviewsCountOverride: (userId) async => 2,
            fetchFavoritesOverride: (userId) async => <String>{},
            fetchActiveListingsOverride: (userId, start, end) async {
              activeCalls++;
              return [];
            },
            fetchSalesOverride: (userId, start, end) async {
              salesCalls++;
              return [];
            },
            fetchPurchasesOverride: (userId, start, end) async {
              purchasesCalls++;
              return [];
            },
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(activeCalls, 1);
    expect(salesCalls, 0);

    // Tap on the 'Sales' tab
    await tester.tap(find.text('Sales'));
    await tester.pumpAndSettle();

    // Now 'Sales' query should have fired
    expect(salesCalls, 1);
    expect(purchasesCalls, 0);

    // Tap on 'Purchases' tab
    await tester.tap(find.text('Purchases'));
    await tester.pumpAndSettle();

    // Now 'Purchases' query should have fired
    expect(purchasesCalls, 1);
  });

  testWidgets('ProfileScreen triggers pagination scroll offset fetch', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    List<List<int>> activeRanges = [];

    // Helper to generate 20 items
    List<dynamic> generateListings(int offset) {
      return List.generate(
        20,
        (index) => {
          'id': 'listing-${offset + index}',
          'title': 'Vinyl Title ${offset + index}',
          'artist': 'Artist',
          'price_cents': 12000,
          'condition_grade': 'NM',
          'grading_method': 'Goldmine',
          'does_skip': false,
          'image_urls': <String>[],
          'seller_id': 'my-user-id',
          'favorite_count': 0,
          'is_sold': false,
          'created_at': DateTime.now().toIso8601String(),
        },
      );
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 600,
            child: ProfileScreen(
              userId: 'my-user-id',
              currentUserIdOverride: 'my-user-id',
              fetchProfileOverride: (userId) async => dummyProfile,
              fetchStatsOverride: (userId) async => dummyStats,
              reviewsCountOverride: (userId) async => 0,
              fetchFavoritesOverride: (userId) async => <String>{},
              fetchActiveListingsOverride: (userId, start, end) async {
                activeRanges.add([start, end]);
                return generateListings(start);
              },
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // First page should load range [0, 19]
    expect(activeRanges.length, 1);
    expect(activeRanges[0], [0, 19]);

    // Retrieve ScrollableState and jump directly to the bottom of the list
    final scrollableState = tester.state<ScrollableState>(
      find.byType(Scrollable),
    );
    scrollableState.position.jumpTo(scrollableState.position.maxScrollExtent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Second page should load range [20, 39]
    expect(activeRanges.length, 2);
    expect(activeRanges[1], [20, 39]);
  });

  testWidgets(
    'ProfileScreen active listings update reactively on listingUpdates stream events',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final mockListing = {
        'id': 'listing-abc',
        'title': 'Original Record',
        'artist': 'Original Artist',
        'price_cents': 5000,
        'media_type': 'Vinyl',
        'condition_grade': 'NM',
        'grading_method': 'Goldmine',
        'does_skip': false,
        'is_sold': false,
        'cover_art_url': null,
        'image_urls': <String>[],
        'seller_id': 'my-user-id',
        'favorite_count': 3,
        'created_at': '2026-01-01T12:00:00Z',
        'profiles': {'username': 'TestCollector', 'avatar_url': ''},
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfileScreen(
              userId: 'my-user-id',
              currentUserIdOverride: 'my-user-id',
              fetchProfileOverride: (userId) async => dummyProfile,
              fetchStatsOverride: (userId) async => dummyStats,
              reviewsCountOverride: (userId) async => 0,
              fetchFavoritesOverride: (userId) async => <String>{},
              fetchActiveListingsOverride: (userId, start, end) async {
                return [mockListing];
              },
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify initial rendering
      expect(find.text('Original Record'), findsOneWidget);
      expect(find.text('Original Artist'), findsOneWidget);
      expect(find.text('₱50.00'), findsOneWidget);

      // Broadcast update reactively
      SupabaseService.instance.notifyListingUpdated({
        'id': 'listing-abc',
        'title': 'Reactively Updated Record',
        'price_cents': 7500,
      });

      // Let the stream and setState propagate
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify that the updated title and price are now rendered on screen without a reload
      expect(find.text('Original Record'), findsNothing);
      expect(find.text('Reactively Updated Record'), findsOneWidget);
      expect(find.text('₱75.00'), findsOneWidget);
    },
  );

  testWidgets(
    'ProfileScreen scrolls to top when navigationTabTaps receives index 3',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final List<List<int>> activeRanges = [];
      List<Map<String, dynamic>> generateListings(int start) {
        return List.generate(
          20,
          (index) => {
            'id': 'listing-$start-$index',
            'title': 'Record $start $index',
            'artist': 'Artist $start $index',
            'price_cents': 5000,
            'media_type': 'Vinyl',
            'condition_grade': 'NM',
            'grading_method': 'Goldmine',
            'does_skip': false,
            'is_sold': false,
            'cover_art_url': null,
            'image_urls': <String>[],
            'seller_id': 'my-user-id',
            'favorite_count': 0,
            'created_at': '2026-01-01T12:00:00Z',
            'profiles': {'username': 'TestCollector', 'avatar_url': ''},
          },
        );
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 600,
              child: ProfileScreen(
                userId: 'my-user-id',
                currentUserIdOverride: 'my-user-id',
                fetchProfileOverride: (userId) async => dummyProfile,
                fetchStatsOverride: (userId) async => dummyStats,
                reviewsCountOverride: (userId) async => 0,
                fetchFavoritesOverride: (userId) async => <String>{},
                fetchActiveListingsOverride: (userId, start, end) async {
                  activeRanges.add([start, end]);
                  return generateListings(start);
                },
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final scrollableState = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scrollableState.position.pixels, 0.0);

      // Scroll down
      scrollableState.position.jumpTo(200.0);
      await tester.pump();
      expect(scrollableState.position.pixels, 200.0);

      // Notify tab tapped for index 3 (Profile tab)
      SupabaseService.instance.notifyNavigationTabTapped(3);

      // Animate to top takes 300ms, let's pump enough time
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      // Verify it scrolls back to 0.0
      expect(scrollableState.position.pixels, 0.0);
    },
  );
}
