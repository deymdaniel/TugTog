import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/models/chat_room.dart';
import 'package:tugtog/screens/chat_room_screen.dart';
import 'package:tugtog/theme/app_theme.dart';

void main() {
  testWidgets('ChatRoomScreen renders correct header elements', (WidgetTester tester) async {
    final room = ChatRoom(
      id: 'room-123',
      listingId: 'listing-456',
      buyerId: 'buyer-789',
      sellerId: 'seller-abc',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      otherMember: {'username': 'seller_alice'},
      listing: {'title': 'Thriller', 'price_cents': 150000, 'media_type': 'CD'},
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChatRoomScreen(
          room: room,
          messagesStreamOverride: Stream.value([]),
          currentUserIdOverride: 'buyer-789',
        ),
      ),
    );

    expect(find.text('Thriller'), findsOneWidget);
  });
}
