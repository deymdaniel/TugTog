// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/app/widgets/force_update_gate.dart';
import 'package:tugtog/core/services/app_version_service.dart';

void main() {
  group('AppVersionService.isVersionOutdated', () {
    test('detects older major, minor, and patch versions numerically', () {
      expect(AppVersionService.isVersionOutdated('1.0.0', '1.0.1'), isTrue);
      expect(AppVersionService.isVersionOutdated('1.2.0', '1.10.0'), isTrue);
      expect(AppVersionService.isVersionOutdated('1.9.9', '2.0.0'), isTrue);
    });

    test('treats equal or newer versions as up to date', () {
      expect(AppVersionService.isVersionOutdated('1.0.0', '1.0.0'), isFalse);
      expect(AppVersionService.isVersionOutdated('1.10.0', '1.2.0'), isFalse);
      expect(AppVersionService.isVersionOutdated('2.0.0', '1.9.9'), isFalse);
    });

    test('ignores build metadata and prerelease suffixes', () {
      expect(
        AppVersionService.isVersionOutdated('1.0.0+42', '1.0.0+99'),
        isFalse,
      );
      expect(AppVersionService.isVersionOutdated('1.0.0-dev', '1.0.1'), isTrue);
      expect(
        AppVersionService.isVersionOutdated('1.2.0-staging+5', '1.1.9'),
        isFalse,
      );
    });

    test('fails open for malformed version strings', () {
      expect(AppVersionService.isVersionOutdated('invalid', '1.0.0'), isFalse);
      expect(AppVersionService.isVersionOutdated('1.0.0', 'bad.ver'), isFalse);
      expect(AppVersionService.isVersionOutdated('', '1.0.0'), isFalse);
    });
  });

  group('ForceUpdateGate', () {
    testWidgets('renders child when version is up to date', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ForceUpdateGate(
            checker: () async =>
                const AppVersionCheckResult.upToDate(currentVersion: '1.2.0'),
            child: const Text('Main App Content'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Main App Content'), findsOneWidget);
      expect(find.text('Update Required'), findsNothing);
    });

    testWidgets('blocks child when force update is required', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ForceUpdateGate(
            checker: () async => const AppVersionCheckResult(
              status: AppVersionStatus.forceUpdateRequired,
              currentVersion: '1.0.0',
              minSupportedVersion: '1.2.0',
              message: 'Critical security update available.',
              storeUrl: 'https://apps.apple.com/app/id123456',
            ),
            child: const Text('Main App Content'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Main App Content'), findsNothing);
      expect(find.text('Update Required'), findsOneWidget);
      expect(find.text('Critical security update available.'), findsOneWidget);
      expect(find.text('Update Now'), findsOneWidget);
    });

    testWidgets('blocks child during maintenance mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ForceUpdateGate(
            checker: () async => const AppVersionCheckResult(
              status: AppVersionStatus.maintenanceMode,
              currentVersion: '1.2.0',
              message: 'Back shortly.',
            ),
            child: const Text('Main App Content'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Main App Content'), findsNothing);
      expect(find.text('Maintenance in Progress'), findsOneWidget);
      expect(find.text('Back shortly.'), findsOneWidget);
      expect(find.text('Update Now'), findsNothing);
    });
  });
}
