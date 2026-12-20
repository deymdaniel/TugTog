import 'dart:io' show Platform;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;

/// Supported runtime environments mapped 1:1 to Flutter flavors.
enum AppEnvironment {
  dev,
  staging,
  prod;

  String get displayName => switch (this) {
    AppEnvironment.dev => 'TugTog Dev',
    AppEnvironment.staging => 'TugTog Staging',
    AppEnvironment.prod => 'TugTog',
  };

  String get bundleId => switch (this) {
    AppEnvironment.dev => 'com.tugtog.tugtog.dev',
    AppEnvironment.staging => 'com.tugtog.tugtog.staging',
    AppEnvironment.prod => 'com.tugtog.tugtog',
  };

  String get deepLinkScheme => switch (this) {
    AppEnvironment.dev => 'tugtog-dev',
    AppEnvironment.staging => 'tugtog-staging',
    AppEnvironment.prod => 'tugtog',
  };

  bool get isDev => this == AppEnvironment.dev;
  bool get isStaging => this == AppEnvironment.staging;
  bool get isProd => this == AppEnvironment.prod;

  static AppEnvironment parse(String raw) {
    final normalized = raw.trim().toLowerCase();
    return switch (normalized) {
      'dev' => AppEnvironment.dev,
      'staging' => AppEnvironment.staging,
      'prod' => AppEnvironment.prod,
      _ => throw EnvConfigException(
        'Invalid APP_ENV "$raw". Expected one of: dev, staging, prod.',
      ),
    };
  }
}

/// Thrown when compile-time environment configuration is missing or unsafe.
final class EnvConfigException implements Exception {
  const EnvConfigException(this.message);

  final String message;

  @override
  String toString() => 'EnvConfigException: $message';
}

/// Strongly typed, fail-fast configuration loaded exclusively from
/// `--dart-define-from-file=config/<env>.json` compile-time defines.
///
/// This class is the single place in `lib/` allowed to call
/// `String.fromEnvironment`.
final class EnvConfig {
  const EnvConfig({
    required this.environment,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    this.revenueCatApiKeyIos = '',
    this.revenueCatApiKeyAndroid = '',
    this.sentryDsn = '',
  });

  final AppEnvironment environment;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String revenueCatApiKeyIos;
  final String revenueCatApiKeyAndroid;
  final String sentryDsn;

  bool get isDev => environment.isDev;
  bool get isStaging => environment.isStaging;
  bool get isProd => environment.isProd;
  String get appDisplayName => environment.displayName;
  String get bundleId => environment.bundleId;
  String get deepLinkScheme => environment.deepLinkScheme;

  String get activeRevenueCatApiKey {
    if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      return revenueCatApiKeyIos;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return revenueCatApiKeyAndroid;
    }
    return '';
  }

  static EnvConfig? _instance;

  static EnvConfig get current {
    final existing = _instance;
    if (existing != null) {
      return existing;
    }
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return const EnvConfig(
        environment: AppEnvironment.dev,
        supabaseUrl: 'http://127.0.0.1:54321',
        supabaseAnonKey: 'test-anon-key',
      );
    }
    throw StateError(
      'EnvConfig.initialize() must be called before accessing EnvConfig.current.',
    );
  }

  @visibleForTesting
  static void setForTesting(EnvConfig? config) {
    _instance = config;
  }

  /// Reads compile-time defines, validates them, caches, and returns the config.
  static EnvConfig initialize({AppEnvironment? expectedEnvironment}) {
    const rawEnv = String.fromEnvironment('APP_ENV');
    const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    const revenueCatApiKeyIos = String.fromEnvironment(
      'REVENUECAT_API_KEY_IOS',
    );
    const revenueCatApiKeyAndroid = String.fromEnvironment(
      'REVENUECAT_API_KEY_ANDROID',
    );
    const sentryDsn = String.fromEnvironment('SENTRY_DSN');

    final config = validate(
      rawEnv: rawEnv,
      supabaseUrl: supabaseUrl,
      supabaseAnonKey: supabaseAnonKey,
      revenueCatApiKeyIos: revenueCatApiKeyIos,
      revenueCatApiKeyAndroid: revenueCatApiKeyAndroid,
      sentryDsn: sentryDsn,
      expectedEnvironment: expectedEnvironment,
    );
    _instance = config;
    return config;
  }

  /// Pure validation helper suitable for unit testing without dart-defines.
  static EnvConfig validate({
    required String rawEnv,
    required String supabaseUrl,
    required String supabaseAnonKey,
    String revenueCatApiKeyIos = '',
    String revenueCatApiKeyAndroid = '',
    String sentryDsn = '',
    AppEnvironment? expectedEnvironment,
    TargetPlatform? platformOverride,
    bool isWebOverride = false,
  }) {
    final trimmedEnv = rawEnv.trim();
    final AppEnvironment env;
    if (trimmedEnv.isEmpty) {
      env = expectedEnvironment ?? AppEnvironment.dev;
    } else {
      final parsed = AppEnvironment.parse(trimmedEnv);
      if (expectedEnvironment != null && parsed != expectedEnvironment) {
        throw EnvConfigException(
          'Flavor entry point expects "${expectedEnvironment.name}" '
          'but APP_ENV is "${parsed.name}". '
          'Check your --dart-define-from-file argument.',
        );
      }
      env = parsed;
    }

    final errors = <String>[];
    final trimmedUrl = supabaseUrl.trim();
    final platform = platformOverride ?? defaultTargetPlatform;

    var effectiveUrl = trimmedUrl;
    if (effectiveUrl.isEmpty) {
      if (env.isDev) {
        if (isWebOverride) {
          effectiveUrl = 'http://localhost:54321';
        } else if (platform == TargetPlatform.android) {
          effectiveUrl = 'http://10.0.2.2:54321';
        } else {
          effectiveUrl = 'http://127.0.0.1:54321';
        }
      } else {
        errors.add('SUPABASE_URL is required in ${env.name} builds.');
      }
    }

    if (effectiveUrl.isNotEmpty) {
      final uri = Uri.tryParse(effectiveUrl);
      if (uri == null ||
          (uri.scheme != 'http' && uri.scheme != 'https') ||
          uri.host.isEmpty) {
        errors.add('SUPABASE_URL "$effectiveUrl" is not a valid HTTP(S) URL.');
      } else if (!env.isDev) {
        if (uri.scheme != 'https') {
          errors.add('SUPABASE_URL must use HTTPS in ${env.name} builds.');
        }
        final host = uri.host.toLowerCase();
        if (host == 'localhost' ||
            host == '127.0.0.1' ||
            host == '10.0.2.2' ||
            host == '::1') {
          errors.add(
            'SUPABASE_URL cannot point to localhost ("$host") in ${env.name} builds.',
          );
        }
      }
    }

    final trimmedAnonKey = supabaseAnonKey.trim();
    if (trimmedAnonKey.isEmpty ||
        trimmedAnonKey == 'your_supabase_anon_key_here' ||
        trimmedAnonKey.toUpperCase().contains('_PLACEHOLDER')) {
      errors.add('SUPABASE_ANON_KEY is missing or still uses a placeholder.');
    }

    final trimmedSentryDsn = sentryDsn.trim();
    if (trimmedSentryDsn.isNotEmpty) {
      final dsnUri = Uri.tryParse(trimmedSentryDsn);
      if (dsnUri == null || dsnUri.scheme != 'https' || dsnUri.host.isEmpty) {
        errors.add('SENTRY_DSN must be a valid HTTPS URL when provided.');
      }
    }

    if (errors.isNotEmpty) {
      final formatted = errors.map((e) => '- $e').join('\n');
      throw EnvConfigException(
        'Invalid ${env.name} configuration:\n$formatted\n'
        'Pass values via --dart-define-from-file=config/${env.name}.json '
        '(see config/env.example.json).',
      );
    }

    return EnvConfig(
      environment: env,
      supabaseUrl: effectiveUrl,
      supabaseAnonKey: trimmedAnonKey,
      revenueCatApiKeyIos: revenueCatApiKeyIos.trim(),
      revenueCatApiKeyAndroid: revenueCatApiKeyAndroid.trim(),
      sentryDsn: trimmedSentryDsn,
    );
  }
}
