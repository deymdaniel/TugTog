import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/features/chat/domain/chat_message.dart';
import 'package:tugtog/features/chat/domain/chat_room.dart';

/// Repository encapsulating chat rooms, real-time messages, offers,
/// and anti-leakage content filtering.
class ChatRepository {
  ChatRepository._internal();

  static final ChatRepository instance = ChatRepository._internal();

  SupabaseClient get _client => SupabaseService.instance.client;

  // Anti-Leakage Filters
  static final _phonePattern = RegExp(
    r'(?:\+?6[\s\-\.]*3[\s\-\.]*9|0[\s\-\.]*9)(?:[\s\-\.]*\d){9}',
  );
  static final _paymentPattern = RegExp(
    r'\b(g\s*cash|gcash|maya|paymaya|bdo|bpi|ubp|union\s*bank|metrobank|rcbc|pnb|bank\s*transfer|deposit)\b',
    caseSensitive: false,
  );
  static final _socialPattern = RegExp(
    r'\b(fb|facebook|ig|instagram|viber|whatsapp|tg|telegram|messenger|discord|line|wechat)\b',
    caseSensitive: false,
  );
  static final _urlPattern = RegExp(
    r'(https?:\/\/[^\s]+)|(www\.[^\s]+)',
    caseSensitive: false,
  );

  Future<List<ChatRoom>> getChatRooms() async {
    final currentUserId = _client.auth.currentUser?.id;
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    final response = await _client
        .from('chat_rooms')
        .select('''
          *,
          listings:listing_id(*),
          buyer:buyer_id(id, username, avatar_url),
          seller:seller_id(id, username, avatar_url)
        ''')
        .or('buyer_id.eq.$currentUserId,seller_id.eq.$currentUserId')
        .order('updated_at', ascending: false);

    return (response as List<dynamic>)
        .map((r) => ChatRoom.fromJson(r as Map<String, dynamic>, currentUserId))
        .toList();
  }

  Future<ChatRoom> getOrCreateChatRoom(
    String listingId,
    String sellerId,
  ) async {
    final currentUserId = _client.auth.currentUser?.id;
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    final existing = await _client
        .from('chat_rooms')
        .select('''
          *,
          listings:listing_id(*),
          buyer:buyer_id(id, username, avatar_url),
          seller:seller_id(id, username, avatar_url)
        ''')
        .eq('listing_id', listingId)
        .eq('buyer_id', currentUserId)
        .maybeSingle();

    if (existing != null) {
      return ChatRoom.fromJson(existing, currentUserId);
    }

    final newRoom = await _client
        .from('chat_rooms')
        .insert({
          'listing_id': listingId,
          'buyer_id': currentUserId,
          'seller_id': sellerId,
        })
        .select('''
          *,
          listings:listing_id(*),
          buyer:buyer_id(id, username, avatar_url),
          seller:seller_id(id, username, avatar_url)
        ''')
        .single();

    return ChatRoom.fromJson(newRoom, currentUserId);
  }

  Stream<List<ChatMessage>> streamMessages(String roomId) {
    return _client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('room_id', roomId)
        .order('created_at', ascending: false)
        .map((list) => list.map(ChatMessage.fromJson).toList());
  }

  Future<void> sendMessage(String roomId, String content) async {
    final currentUserId = _client.auth.currentUser?.id;
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    final trimmedContent = content.trim();
    if (_phonePattern.hasMatch(trimmedContent) ||
        _paymentPattern.hasMatch(trimmedContent) ||
        _socialPattern.hasMatch(trimmedContent) ||
        _urlPattern.hasMatch(trimmedContent)) {
      throw Exception('anti_leakage_violation');
    }

    await _client.from('messages').insert({
      'room_id': roomId,
      'sender_id': currentUserId,
      'content': trimmedContent,
    });
  }

  Future<void> markMessagesAsRead(String roomId) async {
    final currentUserId = _client.auth.currentUser?.id;
    if (currentUserId == null) return;

    await _client.rpc<void>(
      'mark_chat_room_as_read',
      params: {'room_uuid': roomId},
    );
  }

  Future<void> sendOffer(String roomId, int amountCents) async {
    final currentUserId = _client.auth.currentUser?.id;
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    final amountStr = (amountCents / 100).humanizedCurrency('PHP');
    await _client.from('messages').insert({
      'room_id': roomId,
      'sender_id': currentUserId,
      'content': 'Sent an offer for $amountStr',
      'offer_amount_cents': amountCents,
    });
  }

  Future<void> respondToOffer(String messageId, bool isAccepted) async {
    await _client
        .from('messages')
        .update({'offer_status': isAccepted ? 'accepted' : 'declined'})
        .eq('id', messageId);
  }

  Future<void> retractOffer(String messageId) async {
    await _client
        .from('messages')
        .update({'offer_status': 'retracted'})
        .eq('id', messageId);
  }

  Future<int> getOfferCount(String roomId) async {
    final List<dynamic> response = await _client
        .from('messages')
        .select('id')
        .eq('room_id', roomId)
        .not('offer_amount_cents', 'is', null);

    return response.length;
  }
}
