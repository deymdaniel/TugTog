// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/features/chat/presentation/screens/chat_inbox_screen.dart';
import 'package:tugtog/app/theme/app_theme.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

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
    // Initialize Supabase with dummy parameters and mock storage for testing
    await Supabase.initialize(
      url: 'https://placeholder.supabase.co',
      anonKey: 'placeholder-anon-key',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        pkceAsyncStorage: MockGotrueAsyncStorage(),
      ),
    );
  });

  testWidgets('ChatInboxScreen displays empty state when no chats exist', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChatInboxScreen(
          getRoomsOverride: () async => [],
          currentUserIdOverride: 'buyer-789',
        ),
      ),
    );

    // Wait for the async _loadRooms future to resolve and UI to transition
    await tester.pumpAndSettle();

    expect(find.text('Inbox'), findsOneWidget);
    expect(find.text('No buying conversations'), findsOneWidget);
  });
}
