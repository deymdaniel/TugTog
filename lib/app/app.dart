import 'dart:async';
import 'dart:io' show Platform;

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:tugtog/app/presentation/main_navigation_screen.dart';
import 'package:tugtog/app/router/app_router.dart';
import 'package:tugtog/app/theme/app_theme.dart';
import 'package:tugtog/app/widgets/changelog_gate.dart';
import 'package:tugtog/app/widgets/flavor_banner.dart';
import 'package:tugtog/app/widgets/force_update_gate.dart';
import 'package:tugtog/core/config/env_config.dart';
import 'package:tugtog/core/navigation/app_routes.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.envConfig});

  final EnvConfig? envConfig;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSubscription;

  EnvConfig get _env => widget.envConfig ?? EnvConfig.current;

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
    _linkSubscription = _appLinks.uriLinkStream.listen(_handleDeepLink);
    _appLinks.getInitialLink().then((uri) {
      if (uri != null) {
        _handleDeepLink(uri);
      }
    });
  }

  void _handleDeepLink(Uri uri) {
    if (uri.scheme == _env.deepLinkScheme) {
      final isOrderStatus =
          uri.host == 'order-status' ||
          uri.path == '/order-status' ||
          uri.path == 'order-status';
      if (isOrderStatus) {
        final orderId = uri.queryParameters['id'];
        if (orderId != null && orderId.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            navigatorKey.currentState?.pushNamedAndRemoveUntil<void>(
              AppRoutes.orderStatus,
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
      title: _env.appDisplayName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      scrollBehavior: const AlwaysScrollbarBehavior(),
      builder: (context, child) {
        final MediaQueryData mediaQueryData = MediaQuery.of(context);

        return MediaQuery(
          data: mediaQueryData.copyWith(
            textScaler: mediaQueryData.textScaler.clamp(
              maxScaleFactor: 1.1,
            ),
          ),
          child: FlavorBanner(
            environment: _env.environment,
            child: GestureDetector(
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: child!,
            ),
          ),
        );
      },
      home: const ForceUpdateGate(
        child: ChangelogGate(child: MainNavigationScreen()),
      ),
      onGenerateRoute: AppRouter.onGenerateRoute,
    );
  }
}

class AlwaysScrollbarBehavior extends MaterialScrollBehavior {
  const AlwaysScrollbarBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (axisDirectionToAxis(details.direction) == Axis.horizontal) {
      return child;
    }
    return Scrollbar(
      controller: details.controller,
      child: child,
    );
  }
}
