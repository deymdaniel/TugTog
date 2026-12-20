import 'dart:async';

import 'package:flutter/foundation.dart'
    show PlatformDispatcher, kDebugMode, kReleaseMode;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:marionette_flutter/marionette_flutter.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:tugtog/app/app.dart';
import 'package:tugtog/app/providers/app_providers.dart';
import 'package:tugtog/core/logging/app_logger.dart';
import 'package:tugtog/core/services/metadata_engine_service.dart';
import 'package:tugtog/core/services/revenuecat_service.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/features/scanner/data/scan_drafts_service.dart';

Future<void> main() async {
  const sentryDsn = String.fromEnvironment('SENTRY_DSN');
  const appEnv = String.fromEnvironment('APP_ENV', defaultValue: 'dev');

  FlutterError.onError = (FlutterErrorDetails details) {
    if (!kReleaseMode) {
      FlutterError.presentError(details);
    }
    AppLogger.error(
      'FlutterError: ${details.exceptionAsString()}',
      error: details.exception,
      stackTrace: details.stack,
      captureInSentry: sentryDsn.isEmpty,
    );
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    AppLogger.error(
      'Uncaught platform error',
      error: error,
      stackTrace: stack,
      captureInSentry: sentryDsn.isEmpty,
    );
    return true;
  };

  if (sentryDsn.isNotEmpty) {
    await SentryFlutter.init((options) {
      options.dsn = sentryDsn;
      options.environment = appEnv;
      options.tracesSampleRate = kReleaseMode ? 0.2 : 0.0;
      options.sendDefaultPii = false;
    }, appRunner: _bootstrapServicesAndRun);
  } else {
    await _bootstrapServicesAndRun();
  }
}

Future<void> _bootstrapServicesAndRun() async {
  if (kDebugMode) {
    MarionetteBinding.ensureInitialized();
  } else {
    WidgetsFlutterBinding.ensureInitialized();
  }

  // Initialize Local Database (Hive)
  await Hive.initFlutter();

  // Initialize Core Services concurrently
  await Future.wait([
    SupabaseService.instance.initialize(),
    MetadataEngineService.instance.initialize(),
    RevenueCatService.instance.initialize(),
    ScanDraftsService.instance.initialize(),
  ]);

  // Sync subscription status on launch asynchronously to avoid blocking the main thread
  unawaited(
    RevenueCatService.instance.checkAndSyncProStatus().catchError((
      Object e,
      StackTrace st,
    ) {
      AppLogger.error(
        'Background subscription sync failed',
        error: e,
        stackTrace: st,
      );
      return false;
    }),
  );

  // Pre-cache core SVG assets
  try {
    const cdLoader = SvgAssetLoader('assets/svg/cd.svg');
    const vinylLoader = SvgAssetLoader('assets/svg/vinyl.svg');
    await Future.wait([
      svg.cache.putIfAbsent(
        cdLoader.cacheKey(null),
        () => cdLoader.loadBytes(null),
      ),
      svg.cache.putIfAbsent(
        vinylLoader.cacheKey(null),
        () => vinylLoader.loadBytes(null),
      ),
    ]);
  } catch (e, st) {
    AppLogger.error('Error pre-caching SVGs', error: e, stackTrace: st);
  }

  runApp(
    ProviderScope(observers: [AppProviderObserver()], child: const MyApp()),
  );
}
