import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/app/app.dart';
import 'package:tugtog/features/orders/presentation/screens/order_status_screen.dart';
import 'package:tugtog/features/marketplace/presentation/screens/favorites_screen.dart';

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

  testWidgets('MaterialApp resolves /order-status route correctly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    await tester.pump();

    // Trigger navigation using the navigatorKey
    navigatorKey.currentState?.pushNamed(
      '/order-status',
      arguments: 'test-order-id-123',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Verify OrderStatusScreen is pushed with the correct order ID
    expect(find.byType(OrderStatusScreen), findsOneWidget);
    final statusScreen = tester.widget<OrderStatusScreen>(
      find.byType(OrderStatusScreen),
    );
    expect(statusScreen.orderId, 'test-order-id-123');
  });

  testWidgets('MaterialApp resolves /likes route correctly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    await tester.pump();

    // Trigger navigation using the navigatorKey
    navigatorKey.currentState?.pushNamed('/likes');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Verify FavoritesScreen is pushed
    expect(find.byType(FavoritesScreen), findsOneWidget);
  });
}
