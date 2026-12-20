// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/app/widgets/flavor_banner.dart';
import 'package:tugtog/core/config/env_config.dart';

void main() {
  group('AppEnvironment.parse', () {
    test('parses valid environments case-insensitively with trimming', () {
      expect(AppEnvironment.parse('dev'), AppEnvironment.dev);
      expect(AppEnvironment.parse('  Staging '), AppEnvironment.staging);
      expect(AppEnvironment.parse('PROD'), AppEnvironment.prod);
    });

    test('throws EnvConfigException on unknown value', () {
      expect(
        () => AppEnvironment.parse('production'),
        throwsA(isA<EnvConfigException>()),
      );
    });
  });

  group('EnvConfig.validate', () {
    test('uses local gateway fallback in dev when SUPABASE_URL is empty', () {
      final iosCfg = EnvConfig.validate(
        rawEnv: 'dev',
        supabaseUrl: '',
        supabaseAnonKey: 'dev-anon-key',
        platformOverride: TargetPlatform.iOS,
      );
      expect(iosCfg.environment, AppEnvironment.dev);
      expect(iosCfg.supabaseUrl, 'http://127.0.0.1:54321');
      expect(iosCfg.deepLinkScheme, 'tugtog-dev');
      expect(iosCfg.bundleId, 'com.tugtog.tugtog.dev');

      final androidCfg = EnvConfig.validate(
        rawEnv: 'dev',
        supabaseUrl: '',
        supabaseAnonKey: 'dev-anon-key',
        platformOverride: TargetPlatform.android,
      );
      expect(androidCfg.supabaseUrl, 'http://10.0.2.2:54321');

      final webCfg = EnvConfig.validate(
        rawEnv: 'dev',
        supabaseUrl: '',
        supabaseAnonKey: 'dev-anon-key',
        isWebOverride: true,
      );
      expect(webCfg.supabaseUrl, 'http://localhost:54321');
    });

    test('accepts valid HTTPS staging and prod configs', () {
      final stagingCfg = EnvConfig.validate(
        rawEnv: 'staging',
        supabaseUrl: 'https://staging.supabase.co',
        supabaseAnonKey: 'staging-anon-key',
        sentryDsn: 'https://abc@o123.ingest.sentry.io/456',
        expectedEnvironment: AppEnvironment.staging,
      );
      expect(stagingCfg.isStaging, isTrue);
      expect(stagingCfg.appDisplayName, 'TugTog Staging');
      expect(stagingCfg.deepLinkScheme, 'tugtog-staging');

      final prodCfg = EnvConfig.validate(
        rawEnv: 'prod',
        supabaseUrl: 'https://prod.supabase.co',
        supabaseAnonKey: 'prod-anon-key',
        expectedEnvironment: AppEnvironment.prod,
      );
      expect(prodCfg.isProd, isTrue);
      expect(prodCfg.appDisplayName, 'TugTog');
      expect(prodCfg.deepLinkScheme, 'tugtog');
      expect(prodCfg.bundleId, 'com.tugtog.tugtog');
    });

    test('rejects flavor mismatch against expectedEnvironment', () {
      expect(
        () => EnvConfig.validate(
          rawEnv: 'dev',
          supabaseUrl: 'https://prod.supabase.co',
          supabaseAnonKey: 'prod-anon-key',
          expectedEnvironment: AppEnvironment.prod,
        ),
        throwsA(isA<EnvConfigException>()),
      );
    });

    test('rejects non-HTTPS or localhost SUPABASE_URL in staging/prod', () {
      expect(
        () => EnvConfig.validate(
          rawEnv: 'staging',
          supabaseUrl: 'http://staging.supabase.co',
          supabaseAnonKey: 'staging-key',
        ),
        throwsA(isA<EnvConfigException>()),
      );
      expect(
        () => EnvConfig.validate(
          rawEnv: 'prod',
          supabaseUrl: 'https://127.0.0.1:54321',
          supabaseAnonKey: 'prod-key',
        ),
        throwsA(isA<EnvConfigException>()),
      );
      expect(
        () => EnvConfig.validate(
          rawEnv: 'prod',
          supabaseUrl: '',
          supabaseAnonKey: 'prod-key',
        ),
        throwsA(isA<EnvConfigException>()),
      );
    });

    test('rejects missing or placeholder SUPABASE_ANON_KEY', () {
      expect(
        () => EnvConfig.validate(
          rawEnv: 'dev',
          supabaseUrl: 'http://127.0.0.1:54321',
          supabaseAnonKey: '',
        ),
        throwsA(isA<EnvConfigException>()),
      );
      expect(
        () => EnvConfig.validate(
          rawEnv: 'dev',
          supabaseUrl: 'http://127.0.0.1:54321',
          supabaseAnonKey: 'your_supabase_anon_key_here',
        ),
        throwsA(isA<EnvConfigException>()),
      );
      expect(
        () => EnvConfig.validate(
          rawEnv: 'prod',
          supabaseUrl: 'https://prod.supabase.co',
          supabaseAnonKey: 'KEY_PLACEHOLDER',
        ),
        throwsA(isA<EnvConfigException>()),
      );
    });

    test('rejects non-HTTPS SENTRY_DSN when provided', () {
      expect(
        () => EnvConfig.validate(
          rawEnv: 'prod',
          supabaseUrl: 'https://prod.supabase.co',
          supabaseAnonKey: 'prod-key',
          sentryDsn: 'http://insecure.sentry.io/1',
        ),
        throwsA(isA<EnvConfigException>()),
      );
    });
  });

  group('FlavorBanner', () {
    testWidgets('shows DEV banner in dev', (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: FlavorBanner(
            environment: AppEnvironment.dev,
            child: SizedBox(width: 200, height: 200),
          ),
        ),
      );
      final banner = tester.widget<Banner>(find.byType(Banner));
      expect(banner.message, 'DEV');
    });

    testWidgets('shows STAGING banner in staging', (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: FlavorBanner(
            environment: AppEnvironment.staging,
            child: SizedBox(width: 200, height: 200),
          ),
        ),
      );
      final banner = tester.widget<Banner>(find.byType(Banner));
      expect(banner.message, 'STAGING');
    });

    testWidgets('hides banner in prod', (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: FlavorBanner(
            environment: AppEnvironment.prod,
            child: SizedBox(width: 200, height: 200),
          ),
        ),
      );
      expect(find.byType(Banner), findsNothing);
    });
  });
}
