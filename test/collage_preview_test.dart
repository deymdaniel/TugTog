// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/features/scanner/presentation/screens/scan_listing_screen.dart';

void main() {
  testWidgets(
    'ScanListingScreen.buildDraftPreviewCollage builds correct grid for empty items',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ScanListingScreen.buildDraftPreviewCollage([], false);
              },
            ),
          ),
        ),
      );

      // Empty list should render folder icon
      expect(find.byIcon(LucideIcons.folder), findsOneWidget);
    },
  );

  testWidgets(
    'ScanListingScreen.buildDraftPreviewCollage builds correct grid for 1 item',
    (WidgetTester tester) async {
      final items = [
        {'media_type': 'Vinyl'},
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ScanListingScreen.buildDraftPreviewCollage(items, false);
              },
            ),
          ),
        ),
      );

      // 1 item with no image should render LucideIcons.disc
      expect(find.byIcon(LucideIcons.disc), findsOneWidget);
    },
  );

  testWidgets(
    'ScanListingScreen.buildDraftPreviewCollage builds correct grid for 2 items',
    (WidgetTester tester) async {
      final items = [
        {'media_type': 'Vinyl'},
        {'media_type': 'CD'},
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ScanListingScreen.buildDraftPreviewCollage(items, false);
              },
            ),
          ),
        ),
      );

      // 2 items should render disc and music icons
      expect(find.byIcon(LucideIcons.disc), findsOneWidget);
      expect(find.byIcon(LucideIcons.music), findsOneWidget);
      expect(find.byType(Row), findsOneWidget);
    },
  );
}
