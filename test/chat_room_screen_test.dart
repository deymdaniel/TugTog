// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/features/chat/domain/chat_room.dart';
import 'package:tugtog/features/chat/domain/chat_message.dart';
import 'package:tugtog/features/chat/presentation/screens/chat_room_screen.dart';
import 'package:tugtog/app/theme/app_theme.dart';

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

  final room = ChatRoom(
    id: 'room-123',
    listingId: 'listing-456',
    buyerId: 'buyer-789',
    sellerId: 'seller-abc',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
    otherMember: {'username': 'seller_alice'},
    listing: {
      'id': 'listing-456',
      'title': 'Thriller',
      'price_cents': 150000,
      'media_type': 'CD',
    },
  );

  testWidgets('ChatRoomScreen renders correct header elements', (
    WidgetTester tester,
  ) async {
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
    await tester.pumpAndSettle();

    expect(find.text('Thriller'), findsOneWidget);
  });

  testWidgets('ChatRoomScreen displays Tag button for buyer if offer count < 3', (
    WidgetTester tester,
  ) async {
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
    await tester.pumpAndSettle();

    // Verify tag button is visible (since current user is buyer and count is 0 < 3)
    expect(find.byKey(const Key('make_offer_button')), findsOneWidget);
  });

  testWidgets(
    'Pressing Tag button opens Make an Offer modal sheet and validates input',
    (WidgetTester tester) async {
      int? sentCents;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ChatRoomScreen(
            room: room,
            messagesStreamOverride: Stream.value([]),
            currentUserIdOverride: 'buyer-789',
            onSendOfferOverride: (cents) async {
              sentCents = cents;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap the Tag button
      await tester.tap(find.byKey(const Key('make_offer_button')));
      await tester.pumpAndSettle();

      // Bottom sheet is now open
      expect(find.text('Make an Offer'), findsOneWidget);
      expect(find.text('Minimum Offer (70%):'), findsOneWidget);
      expect(
        find.text('₱1050.00'),
        findsOneWidget,
      ); // 70% of 150000 cents (1500.00) = 1050.00

      // Try submitting empty/invalid
      await tester.tap(find.text('Submit Offer'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter an offer amount'), findsOneWidget);

      // Enter a lowball offer
      await tester.enterText(
        find.byType(TextFormField).last,
        '1000.00',
      ); // ₱1,000.00 < ₱1,050.00
      await tester.tap(find.text('Submit Offer'));
      await tester.pumpAndSettle();
      expect(find.text('Offer must be at least ₱1050.00'), findsOneWidget);
      expect(sentCents, isNull);

      // Enter a valid offer
      await tester.enterText(
        find.byType(TextFormField).last,
        '1200.00',
      ); // ₱1,200.00
      await tester.tap(find.text('Submit Offer'));
      await tester.pumpAndSettle();

      // The sheet should close and sentCents should have 120000
      expect(find.text('Make an Offer'), findsNothing);
      expect(sentCents, equals(120000));
    },
  );

  testWidgets('ChatRoomScreen does NOT display Tag button for seller', (
    WidgetTester tester,
  ) async {
    final sellerRoom = ChatRoom(
      id: 'room-123',
      listingId: 'listing-456',
      buyerId: 'buyer-789',
      sellerId: 'seller-abc',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      otherMember: {'username': 'buyer_bob'},
      listing: {
        'id': 'listing-456',
        'title': 'Thriller',
        'price_cents': 150000,
        'media_type': 'CD',
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChatRoomScreen(
          room: sellerRoom,
          messagesStreamOverride: Stream.value([]),
          currentUserIdOverride: 'seller-abc',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify tag button is NOT visible for seller
    expect(find.byKey(const Key('make_offer_button')), findsNothing);
  });

  testWidgets('ChatRoomScreen hides Tag button if offer count >= 3', (
    WidgetTester tester,
  ) async {
    final messages = [
      ChatMessage(
        id: 'msg-1',
        roomId: 'room-123',
        senderId: 'buyer-789',
        content: 'Offer 1',
        isRead: true,
        createdAt: DateTime.now(),
        offerAmountCents: 110000,
        offerStatus: 'declined',
      ),
      ChatMessage(
        id: 'msg-2',
        roomId: 'room-123',
        senderId: 'buyer-789',
        content: 'Offer 2',
        isRead: true,
        createdAt: DateTime.now().add(const Duration(minutes: 1)),
        offerAmountCents: 120000,
        offerStatus: 'declined',
      ),
      ChatMessage(
        id: 'msg-3',
        roomId: 'room-123',
        senderId: 'buyer-789',
        content: 'Offer 3',
        isRead: true,
        createdAt: DateTime.now().add(const Duration(minutes: 2)),
        offerAmountCents: 130000,
        offerStatus: 'pending',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChatRoomScreen(
          room: room,
          messagesStreamOverride: Stream.value(messages),
          currentUserIdOverride: 'buyer-789',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify tag button is NOT visible because offer count is 3
    expect(find.byKey(const Key('make_offer_button')), findsNothing);
  });
}
