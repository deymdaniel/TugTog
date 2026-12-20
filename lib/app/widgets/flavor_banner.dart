// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:tugtog/core/config/env_config.dart';

/// Displays a subtle corner ribbon in non-production flavors so developers and
/// QA testers never confuse Dev or Staging with Production.
class FlavorBanner extends StatelessWidget {
  const FlavorBanner({
    super.key,
    required this.environment,
    required this.child,
  });

  final AppEnvironment environment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (environment.isProd) {
      return child;
    }

    return Banner(
      message: environment.isDev ? 'DEV' : 'STAGING',
      location: BannerLocation.topStart,
      color: environment.isDev
          ? const Color(0xFF0F766E)
          : const Color(0xFFD97706),
      textStyle: const TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 10,
        letterSpacing: 1.0,
      ),
      child: child,
    );
  }
}
