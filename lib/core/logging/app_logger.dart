import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Release-safe structured logger that redacts secrets/PII, routes errors to
/// Sentry when enabled, and suppresses noisy logs in release builds.
class AppLogger {
  AppLogger._();

  static final RegExp _bearerRegex = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _jwtRegex = RegExp(
    r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+',
  );
  static final RegExp _apiKeyRegex = RegExp(
    r'\b(?:xnd|sk|rc|sbp)_[A-Za-z0-9_\-]{8,}\b',
  );
  static final RegExp _emailRegex = RegExp(
    r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
  );

  /// Redacts bearer tokens, JWTs, known API secret key prefixes, and emails.
  static String redactSensitive(String input) {
    return input
        .replaceAll(_bearerRegex, 'Bearer [REDACTED]')
        .replaceAll(_jwtRegex, '[REDACTED_JWT]')
        .replaceAll(_apiKeyRegex, '[REDACTED_KEY]')
        .replaceAll(_emailRegex, '[REDACTED_EMAIL]');
  }

  static void debug(String message) {
    if (!kReleaseMode) {
      debugPrint('[DEBUG] ${redactSensitive(message)}');
    }
  }

  static void info(String message) {
    if (!kReleaseMode) {
      debugPrint('[INFO] ${redactSensitive(message)}');
    }
  }

  static void warning(String message) {
    if (!kReleaseMode) {
      debugPrint('[WARN] ${redactSensitive(message)}');
    }
  }

  static void error(
    String message, {
    Object? error,
    StackTrace? stackTrace,
    bool captureInSentry = true,
  }) {
    final safeMessage = redactSensitive(message);
    if (!kReleaseMode) {
      final safeError = error != null ? redactSensitive(error.toString()) : '';
      debugPrint('[ERROR] $safeMessage${error != null ? ': $safeError' : ''}');
      if (stackTrace != null) {
        debugPrint(stackTrace.toString());
      }
    }

    if (captureInSentry && Sentry.isEnabled) {
      unawaited(
        Sentry.captureException(
          error ?? Exception(safeMessage),
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
