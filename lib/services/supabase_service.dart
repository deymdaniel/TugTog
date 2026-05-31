import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io' show Platform;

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
}
