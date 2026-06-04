import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io' show Platform;
import 'package:tugtog/models/chat_room.dart';
import 'package:tugtog/models/chat_message.dart';

class SupabaseService {
  static final SupabaseService instance = SupabaseService._internal();

  SupabaseService._internal();

  SupabaseClient get client => Supabase.instance.client;

  String get resolvedUrl {
    const envUrl = String.fromEnvironment('SUPABASE_URL');
    if (envUrl.isNotEmpty) {
      return envUrl;
    }
    if (kIsWeb) {
      return 'http://localhost:54321';
    } else if (Platform.isAndroid) {
      return 'http://10.0.2.2:54321'; // Android emulator gateway
    } else {
      // Fallback to host Mac IP for physical iOS devices
      return 'http://192.168.0.203:54321';
    }
  }

  Future<void> initialize() async {
    const envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

    if (envAnonKey.isEmpty) {
      throw Exception('SUPABASE_ANON_KEY is missing. Pass it via --dart-define-from-file=.env');
    }

    await Supabase.initialize(
      url: resolvedUrl,
      anonKey: envAnonKey,
    );
  }

  /// Formats image URLs. Routes Discogs images through our secure edge function proxy.
  String getImageUrl(String originalUrl) {
    if (originalUrl.isEmpty) return originalUrl;
    if (originalUrl.contains('discogs.com')) {
      return '$resolvedUrl/functions/v1/discogs-proxy?action=image&url=${Uri.encodeComponent(originalUrl)}';
    }
    return originalUrl;
  }

  /// Returns authentication headers needed to access edge function image proxies
  Map<String, String> get authHeaders => {
    'Authorization': 'Bearer ${client.auth.currentSession?.accessToken ?? ''}',
  };

  /// Normalizes raw genre and style strings from Discogs into clean, single-word tags,
  /// preserving official multi-word genre tokens (e.g. 'Hip Hop', 'New Age', 'R&B / Soul').
  List<String> normalizeGenres(List<dynamic> rawGenres) {
    final Set<String> normalized = {};
    for (var raw in rawGenres) {
      if (raw == null) continue;
      final String str = raw.toString().trim();
      if (str.isEmpty) continue;

      final lowerStr = str.toLowerCase();
      if (lowerStr == 'hip hop') {
        normalized.add('Hip Hop');
      } else if (lowerStr == 'new age') {
        normalized.add('New Age');
      } else if (lowerStr.contains('r&b') || lowerStr.contains('soul')) {
        // Map any representation of R&B or Soul to 'R&B / Soul' to align with Explore filters
        normalized.add('R&B / Soul');
        if (lowerStr.contains('funk')) {
          normalized.add('Funk');
        }
      } else {
        // Split by spaces and slashes (e.g. "Nu Metal" -> ["Nu", "Metal"], "Hard Rock" -> ["Hard", "Rock"])
        final parts = str.split(RegExp(r'[\s/]+'));
        for (var part in parts) {
          final cleaned = part.replaceAll(RegExp(r'[^\w&+-]'), '').trim();
          if (cleaned.isNotEmpty) {
            String capitalized;
            final cleanedLower = cleaned.toLowerCase();
            if (cleanedLower == 'r&b') {
              capitalized = 'R&B / Soul';
            } else if (cleanedLower == 'k-pop') {
              capitalized = 'K-Pop';
            } else if (cleanedLower == 'j-pop') {
              capitalized = 'J-Pop';
            } else {
              capitalized = cleaned[0].toUpperCase() + cleaned.substring(1).toLowerCase();
            }
            normalized.add(capitalized);
          }
        }
      }
    }
    return normalized.toList();
  }

  Future<List<ChatRoom>> getChatRooms() async {
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null) throw Exception("User not authenticated");

    final response = await client
        .from('chat_rooms')
        .select('''
          *,
          listings:listing_id(*),
          buyer:buyer_id(id, username, avatar_url),
          seller:seller_id(id, username, avatar_url)
        ''')
        .or('buyer_id.eq.$currentUserId,seller_id.eq.$currentUserId')
        .order('updated_at', ascending: false);

    return (response as List)
        .map((r) => ChatRoom.fromJson(r, currentUserId))
        .toList();
  }

  Future<ChatRoom> getOrCreateChatRoom(String listingId, String sellerId) async {
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null) throw Exception("User not authenticated");

    final existing = await client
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

    final newRoom = await client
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
    return client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('room_id', roomId)
        .order('created_at', ascending: false)
        .map((list) => list.map((m) => ChatMessage.fromJson(m)).toList());
  }

  Future<void> sendMessage(String roomId, String content) async {
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null) throw Exception("User not authenticated");

    await client.from('messages').insert({
      'room_id': roomId,
      'sender_id': currentUserId,
      'content': content.trim(),
    });
  }

  Future<void> markMessagesAsRead(String roomId) async {
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null) return;

    await client
        .from('messages')
        .update({'is_read': true})
        .eq('room_id', roomId)
        .neq('sender_id', currentUserId)
        .eq('is_read', false);
  }

  Future<void> sendOffer(String roomId, int amountCents) async {
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null) throw Exception("User not authenticated");

    final amountStr = (amountCents / 100).toStringAsFixed(2);
    await client.from('messages').insert({
      'room_id': roomId,
      'sender_id': currentUserId,
      'content': 'Sent an offer for ₱$amountStr',
      'offer_amount_cents': amountCents,
    });
  }

  Future<void> respondToOffer(String messageId, bool isAccepted) async {
    await client
        .from('messages')
        .update({
          'offer_status': isAccepted ? 'accepted' : 'declined',
        })
        .eq('id', messageId);
  }

  Future<void> retractOffer(String messageId) async {
    await client
        .from('messages')
        .update({
          'offer_status': 'retracted',
        })
        .eq('id', messageId);
  }

  Future<int> getOfferCount(String roomId) async {
    final response = await client
        .from('messages')
        .select('id')
        .eq('room_id', roomId)
        .not('offer_amount_cents', 'is', null);
    
    return (response as List).length;
  }
}
