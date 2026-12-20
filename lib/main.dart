import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart'
    show PlatformDispatcher, kDebugMode, kIsWeb, kReleaseMode;
import 'package:marionette_flutter/marionette_flutter.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app_links/app_links.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/services/metadata_engine_service.dart';
import 'package:tugtog/services/revenuecat_service.dart';
import 'package:tugtog/services/scan_drafts_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/screens/main_navigation_screen.dart';
import 'package:tugtog/screens/order_status_screen.dart';
import 'package:tugtog/screens/favorites_screen.dart';
import 'package:tugtog/utils/app_logger.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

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

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    if (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST')) {
      _initDeepLinks();
    }
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  void _initDeepLinks() {
    // Handle incoming links when app is running (Warm resume)
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      _handleDeepLink(uri);
    });

    // Handle initial link when app is launched from cold state
    _appLinks.getInitialLink().then((uri) {
      if (uri != null) {
        _handleDeepLink(uri);
      }
    });
  }

  void _handleDeepLink(Uri uri) {
    if (uri.scheme == 'tugtog') {
      final isOrderStatus =
          uri.host == 'order-status' ||
          uri.path == '/order-status' ||
          uri.path == 'order-status';
      if (isOrderStatus) {
        final orderId = uri.queryParameters['id'];
        if (orderId != null && orderId.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            navigatorKey.currentState?.pushNamedAndRemoveUntil(
              '/order-status',
              (route) => route.isFirst,
              arguments: orderId,
            );
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'TugTog',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system, // Adapt to OS configuration
      builder: (context, child) => GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: child!,
      ),
      home: const MainNavigationScreen(),
      onGenerateRoute: (settings) {
        if (settings.name == '/order-status') {
          final orderId = (settings.arguments is String)
              ? settings.arguments as String
              : '';
          return MaterialPageRoute(
            builder: (context) => OrderStatusScreen(orderId: orderId),
          );
        }
        if (settings.name == '/likes') {
          return MaterialPageRoute(
            builder: (context) => const FavoritesScreen(),
          );
        }
        return null;
      },
    );
  }
}
