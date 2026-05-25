import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io' show Platform;

class SupabaseService {
  static final SupabaseService instance = SupabaseService._internal();

  SupabaseService._internal();

  SupabaseClient get client => Supabase.instance.client;

  Future<void> initialize() async {
    // Config via environment variables (--dart-define) or intelligent local defaults
    const envUrl = String.fromEnvironment('SUPABASE_URL');
    const envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

    final String url;
    if (envUrl.isNotEmpty) {
      url = envUrl;
    } else {
      // Local Supabase defaults depending on target platform
      if (kIsWeb) {
        url = 'http://localhost:54321';
      } else if (Platform.isAndroid) {
        url = 'http://10.0.2.2:54321'; // Android emulator gateway to host localhost
      } else {
        url = 'http://localhost:54321'; // iOS simulator and desktop
      }
    }

    final String anonKey = envAnonKey.isNotEmpty
        ? envAnonKey
        : 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH';

    await Supabase.initialize(
      url: url,
      anonKey: anonKey,
    );
  }
}
