import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/screens/chat_inbox_screen.dart';
import 'package:tugtog/theme/app_theme.dart';

void main() {
  testWidgets('ChatInboxScreen displays empty state when no chats exist', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChatInboxScreen(
          getRoomsOverride: () async => [],
        ),
      ),
    );

    // Wait for the async _loadRooms future to resolve and UI to transition
    await tester.pumpAndSettle();

    expect(find.text('MESSAGES'), findsOneWidget);
    expect(find.text('No conversations yet'), findsOneWidget);
  });
}
