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
        // Fallback to host Mac IP so physical iOS devices on the local Wi-Fi can connect.
        // If your host IP changes, pass --dart-define=SUPABASE_URL=http://<new-ip>:54321
        url = 'http://192.168.0.203:54321';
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
