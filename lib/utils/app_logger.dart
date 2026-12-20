import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Release-safe structured logger that routes errors to Sentry when enabled
/// and suppresses noisy debug/info/warning logs in release builds.
class AppLogger {
  AppLogger._();

  static void debug(String message) {
    if (!kReleaseMode) {
      debugPrint('[DEBUG] $message');
    }
  }

  static void info(String message) {
    if (!kReleaseMode) {
      debugPrint('[INFO] $message');
    }
  }

  static void warning(String message) {
    if (!kReleaseMode) {
      debugPrint('[WARN] $message');
    }
  }

  static void error(
    String message, {
    Object? error,
    StackTrace? stackTrace,
    bool captureInSentry = true,
  }) {
    if (!kReleaseMode) {
      debugPrint('[ERROR] $message${error != null ? ': $error' : ''}');
      if (stackTrace != null) {
        debugPrint(stackTrace.toString());
      }
    }

    if (captureInSentry && Sentry.isEnabled) {
      unawaited(
        Sentry.captureException(
          error ?? Exception(message),
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
