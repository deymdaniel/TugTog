import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/features/chat/domain/chat_room.dart';
import 'package:tugtog/features/chat/domain/chat_message.dart';

void main() {
  test('ChatRoom serializes from JSON correctly', () {
    final json = {
      'id': 'room-123',
      'listing_id': 'listing-456',
      'buyer_id': 'buyer-789',
      'seller_id': 'seller-abc',
      'created_at': '2026-06-04T12:00:00.000Z',
      'updated_at': '2026-06-04T12:05:00.000Z',
      'listings': {'id': 'listing-456', 'title': 'Dark Side of the Moon'},
      'buyer': {'id': 'buyer-789', 'username': 'buyer_bob'},
      'seller': {'id': 'seller-abc', 'username': 'seller_alice'},
      'last_message': 'Is it available?',
      'unread_buyer_count': 2,
    };

    final room = ChatRoom.fromJson(json, 'buyer-789');
    expect(room.id, 'room-123');
    expect(room.otherMember?['username'], 'seller_alice');
    expect(room.lastMessageContent, 'Is it available?');
    expect(room.unreadCount, 2);
  });

  test('ChatMessage serializes from JSON correctly', () {
    final json = {
      'id': 'msg-999',
      'room_id': 'room-123',
      'sender_id': 'buyer-789',
      'content': 'Hello!',
      'is_read': false,
      'created_at': '2026-06-04T12:05:00.000Z',
      'offer_amount_cents': 150000,
      'offer_status': 'pending',
      'offer_expires_at': '2026-06-04T12:05:00.000Z',
    };

    final msg = ChatMessage.fromJson(json);
    expect(msg.id, 'msg-999');
    expect(msg.content, 'Hello!');
    expect(msg.isRead, false);
    expect(msg.offerAmountCents, 150000);
    expect(msg.offerStatus, 'pending');
    expect(msg.offerExpiresAt, isNotNull);
  });
}
