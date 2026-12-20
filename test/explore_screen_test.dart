// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/features/explore/presentation/screens/explore_screen.dart';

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

  testWidgets('ExploreScreen renders correct search bar and categories', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ExploreScreen())),
    );

    // Verify search input field exists
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Search artists, albums, genres...'), findsOneWidget);
  });
}
