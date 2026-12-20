import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import 'dart:async';
import 'package:tugtog/models/chat_room.dart';
import 'package:tugtog/models/chat_message.dart';
import 'package:tugtog/utils/app_logger.dart';

class SupabaseService {
  static final SupabaseService instance = SupabaseService._internal();

  SupabaseService._internal();

  SupabaseClient get client => Supabase.instance.client;

  StreamController<Map<String, dynamic>> _listingUpdatesController =
      StreamController<Map<String, dynamic>>.broadcast();
  StreamController<int> _navigationTabTapsController =
      StreamController<int>.broadcast();
  StreamSubscription<AuthState>? _authStateSubscription;

  Stream<Map<String, dynamic>> get listingUpdates {
    if (_listingUpdatesController.isClosed) {
      _listingUpdatesController =
          StreamController<Map<String, dynamic>>.broadcast();
    }
    return _listingUpdatesController.stream;
  }

  void notifyListingUpdated(Map<String, dynamic> data) {
    if (!_listingUpdatesController.isClosed) {
      _listingUpdatesController.add(data);
    }
  }

  Stream<int> get navigationTabTaps {
    if (_navigationTabTapsController.isClosed) {
      _navigationTabTapsController = StreamController<int>.broadcast();
    }
    return _navigationTabTapsController.stream;
  }

  void notifyNavigationTabTapped(int index) {
    if (!_navigationTabTapsController.isClosed) {
      _navigationTabTapsController.add(index);
    }
  }

  Future<void> dispose() async {
    await _authStateSubscription?.cancel();
    _authStateSubscription = null;
    if (!_listingUpdatesController.isClosed) {
      await _listingUpdatesController.close();
    }
    if (!_navigationTabTapsController.isClosed) {
      await _navigationTabTapsController.close();
    }
  }

  /// Resolves the Supabase URL, checking for '--dart-define' / environment parameters first.
  /// Falls back to local development URLs if no production environment variable is defined.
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
      // Fallback to local gateway for physical iOS/Mac devices
      return 'http://127.0.0.1:54321';
    }
  }

  /// Initializes the Supabase client.
  /// Expects SUPABASE_ANON_KEY to be supplied at compile-time via --dart-define-from-file.
  Future<void> initialize() async {
    const envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

    if (envAnonKey.isEmpty) {
      throw Exception(
        'SUPABASE_ANON_KEY is missing. Pass it via --dart-define-from-file=.env or --dart-define-from-file=.env.production',
      );
    }

    await Supabase.initialize(url: resolvedUrl, anonKey: envAnonKey);

    // Update last_seen_at when the app launches if a session exists
    if (client.auth.currentSession != null) {
      unawaited(updateLastSeen());
    }

    // Update last_seen_at on auth state transitions
    await _authStateSubscription?.cancel();
    _authStateSubscription = client.auth.onAuthStateChange.listen((data) {
      final event = data.event;
      if (event == AuthChangeEvent.signedIn ||
          event == AuthChangeEvent.tokenRefreshed ||
          event == AuthChangeEvent.initialSession) {
        unawaited(updateLastSeen());
      }
    });
  }

  Future<void> updateLastSeen() async {
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null) return;
    try {
      await client
          .from('profiles')
          .update({'last_seen_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', currentUserId);
    } catch (e, st) {
      AppLogger.error(
        'Failed to update last_seen_at',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Formats image URLs. Routes Discogs images through our secure edge function proxy.
  String getImageUrl(String originalUrl) {
    if (originalUrl.isEmpty) return originalUrl;
    if (originalUrl.contains('discogs.com')) {
      return '$resolvedUrl/functions/v1/discogs-fallback?action=image&url=${Uri.encodeComponent(originalUrl)}';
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
        // Do not split by space to preserve multi-word genres like "Melodic Hardcore".
        // Split by slashes if any (e.g. "Rock/Pop")
        final parts = str.split('/');
        for (var part in parts) {
          final cleaned = part.trim();
          if (cleaned.isNotEmpty) {
            String capitalized;
            final cleanedLower = cleaned.toLowerCase();
            if (cleanedLower == 'r&b' || cleanedLower == 'r&b / soul') {
              capitalized = 'R&B / Soul';
            } else if (cleanedLower == 'k-pop') {
              capitalized = 'K-Pop';
            } else if (cleanedLower == 'j-pop') {
              capitalized = 'J-Pop';
            } else {
              // Title case logic that preserves spaces and hyphens
              capitalized = cleaned
                  .split(RegExp(r'\s+'))
                  .map((w) {
                    return w
                        .split('-')
                        .map((sub) {
                          if (sub.isEmpty) return '';
                          return sub[0].toUpperCase() +
                              sub.substring(1).toLowerCase();
                        })
                        .join('-');
                  })
                  .join(' ');
            }
            normalized.add(capitalized);
          }
        }
      }
    }
    return normalized.toList();
  }

  Future<void> updateListing(
    String listingId,
    Map<String, dynamic> data,
    List<String>? currentImageUrls,
  ) async {
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null) throw Exception("User not authenticated");

    List<String> finalImageUrls = [];
    final customImages = data['custom_images'] as List<String>?;

    if (customImages != null) {
      for (int i = 0; i < customImages.length; i++) {
        final path = customImages[i];
        if (path.startsWith('http')) {
          finalImageUrls.add(path);
        } else {
          final file = File(path);
          final fileName =
              '${DateTime.now().millisecondsSinceEpoch}_custom_$i.jpg';
          final filePath = '$currentUserId/$fileName';
          await client.storage.from('listing_images').upload(filePath, file);
          final url = client.storage
              .from('listing_images')
              .getPublicUrl(filePath);
          finalImageUrls.add(url);
        }
      }
    }

    // Cleanup logic for orphaned images
    if (currentImageUrls != null) {
      final urlsToDelete = currentImageUrls
          .where((url) => !finalImageUrls.contains(url))
          .toList();
      if (urlsToDelete.isNotEmpty) {
        // Extract paths from URLs
        // URL format: .../storage/v1/object/public/listing_images/seller_id/filename.jpg
        List<String> pathsToDelete = [];
        for (final url in urlsToDelete) {
          try {
            final uri = Uri.parse(url);
            final segments = uri.pathSegments;
            final bucketIndex = segments.indexOf('listing_images');
            if (bucketIndex != -1 && bucketIndex + 1 < segments.length) {
              final path = segments.sublist(bucketIndex + 1).join('/');
              pathsToDelete.add(path);
            }
          } catch (e) {
            // ignore parse errors
          }
        }
        if (pathsToDelete.isNotEmpty) {
          await client.storage.from('listing_images').remove(pathsToDelete);
        }
      }
    }

    final updatedData = {
      'id': listingId,
      'price_cents': (double.parse(data['price'].toString()) * 100).toInt(),
      'condition_grade': data['condition'],
      'grading_method': data['grading_method'],
      'does_skip': data['does_skip'],
      'notes': data['notes'] ?? '',
      'title': data['title'],
      'artist': data['artist'],
      'media_type': data['media_type'],
      'genre': normalizeGenres(
        List<dynamic>.from((data['genres'] as List<dynamic>?) ?? <dynamic>[]),
      ),
      'image_urls': finalImageUrls.isNotEmpty ? finalImageUrls : null,
    };

    await client.from('listings').update(updatedData).eq('id', listingId);
    notifyListingUpdated(updatedData);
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

    return (response as List<dynamic>)
        .map((r) => ChatRoom.fromJson(r as Map<String, dynamic>, currentUserId))
        .toList();
  }

  Future<ChatRoom> getOrCreateChatRoom(
    String listingId,
    String sellerId,
  ) async {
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

  Future<void> sendMessage(String roomId, String content) async {
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null) throw Exception("User not authenticated");

    final trimmedContent = content.trim();
    if (_phonePattern.hasMatch(trimmedContent) ||
        _paymentPattern.hasMatch(trimmedContent) ||
        _socialPattern.hasMatch(trimmedContent) ||
        _urlPattern.hasMatch(trimmedContent)) {
      throw Exception('anti_leakage_violation');
    }

    await client.from('messages').insert({
      'room_id': roomId,
      'sender_id': currentUserId,
      'content': content.trim(),
    });
  }

  Future<void> markMessagesAsRead(String roomId) async {
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null) return;

    await client.rpc<void>(
      'mark_chat_room_as_read',
      params: {'room_uuid': roomId},
    );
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
        .update({'offer_status': isAccepted ? 'accepted' : 'declined'})
        .eq('id', messageId);
  }

  Future<void> retractOffer(String messageId) async {
    await client
        .from('messages')
        .update({'offer_status': 'retracted'})
        .eq('id', messageId);
  }

  Future<int> getOfferCount(String roomId) async {
    final List<dynamic> response = await client
        .from('messages')
        .select('id')
        .eq('room_id', roomId)
        .not('offer_amount_cents', 'is', null);

    return response.length;
  }

  Future<void> requestPasswordReset(String email) async {
    await client.auth.resetPasswordForEmail(email);
  }

  Future<void> verifyOtpAndResetPassword(
    String email,
    String token,
    String newPassword,
  ) async {
    // If the user already verified the OTP in a previous attempt (but the password update failed
    // due to being too weak or matching the old password), they will already have an active session.
    // We can just update their password directly.
    final session = client.auth.currentSession;
    if (session != null && client.auth.currentUser?.email == email) {
      try {
        await client.auth.updateUser(UserAttributes(password: newPassword));
        return; // Success
      } catch (e) {
        // If it fails with a password validation error, we want to throw it to the UI.
        // If it fails for another reason, we fall through and try verifying the OTP again.
        if (e.toString().contains('different from the old password') ||
            e.toString().contains('same password') ||
            e.toString().contains('weak_password') ||
            e.toString().contains('Password should contain')) {
          rethrow;
        }
      }
    }

    // Normal flow: verify the 6-digit code. This consumes the code and creates a session.
    await client.auth.verifyOTP(
      email: email,
      token: token,
      type: OtpType.recovery,
    );

    // Now that the session is established, update the password.
    await client.auth.updateUser(UserAttributes(password: newPassword));
  }
}
