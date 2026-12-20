// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/features/explore/presentation/screens/watchlist_screen.dart';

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
    try {
      await Supabase.initialize(
        url: 'https://placeholder.supabase.co',
        anonKey: 'placeholder-anon-key',
        authOptions: const FlutterAuthClientOptions(
          localStorage: EmptyLocalStorage(),
          pkceAsyncStorage: MockGotrueAsyncStorage(),
        ),
      );
    } catch (_) {}
  });

  testWidgets('WatchlistScreen renders correctly with empty searches', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: WatchlistScreen(savedSearches: [])),
    );

    // Initial state check
    expect(find.text('Your Watchlist'), findsOneWidget);
  });
}
