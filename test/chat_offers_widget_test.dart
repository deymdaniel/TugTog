// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/features/chat/domain/chat_message.dart';
import 'package:tugtog/features/chat/domain/chat_room.dart';
import 'package:tugtog/features/chat/presentation/widgets/chat_offer_bubble.dart';
import 'package:tugtog/app/theme/app_theme.dart';

void main() {
  final testRoom = ChatRoom(
    id: 'room-123',
    listingId: 'listing-456',
    buyerId: 'buyer-789',
    sellerId: 'seller-abc',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
    otherMember: {'username': 'seller_alice'},
    listing: {'title': 'Thriller', 'price_cents': 150000, 'media_type': 'CD'},
  );

  testWidgets(
    'ChatOfferBubble renders pending state for seller with Decline and Accept buttons',
    (WidgetTester tester) async {
      final message = ChatMessage(
        id: 'msg-1',
        roomId: 'room-123',
        senderId: 'buyer-789',
        content: 'Sent an offer for ₱1,200.00',
        isRead: false,
        createdAt: DateTime.now(),
        offerAmountCents: 120000,
        offerStatus: 'pending',
      );

      bool respondCalled = false;
      bool responseVal = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: ChatOfferBubble(
              message: message,
              room: testRoom,
              isMe: false,
              currentUserId: 'seller-abc',
              onRespondToOfferOverride: (accept) async {
                respondCalled = true;
                responseVal = accept;
              },
            ),
          ),
        ),
      );

      expect(find.text('SPECIAL OFFER'), findsOneWidget);
      expect(find.text('PENDING'), findsOneWidget);
      expect(find.text('₱1200.00'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);

      // Tap Accept
      await tester.tap(find.text('Accept'));
      await tester.pump();
      expect(respondCalled, isTrue);
      expect(responseVal, isTrue);
    },
  );

  testWidgets(
    'ChatOfferBubble renders pending state for buyer with Retract button',
    (WidgetTester tester) async {
      final message = ChatMessage(
        id: 'msg-1',
        roomId: 'room-123',
        senderId: 'buyer-789',
        content: 'Sent an offer for ₱1,200.00',
        isRead: false,
        createdAt: DateTime.now(),
        offerAmountCents: 120000,
        offerStatus: 'pending',
      );

      bool retractCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: ChatOfferBubble(
              message: message,
              room: testRoom,
              isMe: true,
              currentUserId: 'buyer-789',
              onRetractOfferOverride: () async {
                retractCalled = true;
              },
            ),
          ),
        ),
      );

      expect(find.text('PENDING'), findsOneWidget);
      expect(find.text('Retract Offer'), findsOneWidget);

      // Tap Retract
      await tester.tap(find.text('Retract Offer'));
      await tester.pump();
      expect(retractCalled, isTrue);
    },
  );

  testWidgets(
    'ChatOfferBubble renders accepted state with Buy Now button for buyer',
    (WidgetTester tester) async {
      final message = ChatMessage(
        id: 'msg-1',
        roomId: 'room-123',
        senderId: 'buyer-789',
        content: 'Sent an offer for ₱1,200.00',
        isRead: false,
        createdAt: DateTime.now(),
        offerAmountCents: 120000,
        offerStatus: 'accepted',
        offerExpiresAt: DateTime.now().add(const Duration(hours: 24)),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: ChatOfferBubble(
              message: message,
              room: testRoom,
              isMe: true,
              currentUserId: 'buyer-789',
            ),
          ),
        ),
      );

      expect(find.text('ACCEPTED'), findsOneWidget);
      expect(find.text('Buy Now at Offer Price'), findsOneWidget);
    },
  );
}
