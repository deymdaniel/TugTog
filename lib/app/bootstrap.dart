import 'dart:async';

import 'package:flutter/foundation.dart'
    show PlatformDispatcher, kDebugMode, kReleaseMode;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:marionette_flutter/marionette_flutter.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:tugtog/app/app.dart';
import 'package:tugtog/app/providers/app_providers.dart';
import 'package:tugtog/app/widgets/friendly_error_view.dart';
import 'package:tugtog/core/config/env_config.dart';
import 'package:tugtog/core/logging/app_logger.dart';
import 'package:tugtog/core/services/metadata_engine_service.dart';
import 'package:tugtog/core/services/revenuecat_service.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/features/scanner/data/scan_drafts_service.dart';

/// Shared application bootstrap invoked by flavor entry points.
Future<void> bootstrap({AppEnvironment? expectedEnvironment}) async {
  // Validate compile-time environment config before initializing any service.
  final config = EnvConfig.initialize(expectedEnvironment: expectedEnvironment);

  FlutterError.onError = (FlutterErrorDetails details) {
    if (!kReleaseMode) {
      FlutterError.presentError(details);
    }
    AppLogger.error(
      'FlutterError: ${details.exceptionAsString()}',
      error: details.exception,
      stackTrace: details.stack,
      captureInSentry: config.sentryDsn.isEmpty,
    );
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    AppLogger.error(
      'Uncaught platform error',
      error: error,
      stackTrace: stack,
      captureInSentry: config.sentryDsn.isEmpty,
    );
    return true;
  };

  ErrorWidget.builder = (FlutterErrorDetails details) =>
      FriendlyErrorView(details: details);

  if (config.sentryDsn.isNotEmpty) {
    await SentryFlutter.init((options) {
      options.dsn = config.sentryDsn;
      options.environment = config.environment.name;
      options.tracesSampleRate = kReleaseMode ? 0.2 : 0.0;
      options.sendDefaultPii = false;
      options.beforeSend = (SentryEvent event, Hint hint) {
        final rawFormatted = event.message?.formatted;
        if (rawFormatted != null) {
          event.message = SentryMessage(
            AppLogger.redactSensitive(rawFormatted),
          );
        }
        final user = event.user;
        if (user != null) {
          event.user = SentryUser(
            id: user.id,
            username: user.username,
            data: user.data,
            geo: user.geo,
          );
        }
        return event;
      };
    }, appRunner: () => _bootstrapServicesAndRun(config));
  } else {
    await _bootstrapServicesAndRun(config);
  }
}

Future<void> _bootstrapServicesAndRun(EnvConfig config) async {
  if (kDebugMode) {
    MarionetteBinding.ensureInitialized();
  } else {
    WidgetsFlutterBinding.ensureInitialized();
  }

  // Initialize Local Database (Hive)
  await Hive.initFlutter();

  // Initialize intl date formatting symbols for user locales
  await initializeDateFormatting();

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
    ProviderScope(
      overrides: [envConfigProvider.overrideWithValue(config)],
      observers: [AppProviderObserver()],
      child: MyApp(envConfig: config),
    ),
  );
}
