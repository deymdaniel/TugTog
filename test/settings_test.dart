// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/features/profile/presentation/screens/settings_screen.dart';
import 'package:tugtog/app/theme/app_theme.dart';

void main() {
  testWidgets(
    'SettingsScreen renders tiles and tapping Discogs attribution opens dialog',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.lightTheme, home: const SettingsScreen()),
      );

      // Verify key titles are present
      expect(find.text('SETTINGS'), findsOneWidget);
      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.text('Discogs Data Attribution'), findsOneWidget);

      // Tap Discogs Data Attribution
      final attributionTile = find.text('Discogs Data Attribution');
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(attributionTile);
      await tester.pumpAndSettle();

      // Verify AlertDialog is shown with correct legal notice text
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('DISCOGS LEGAL NOTICE'), findsOneWidget);
      expect(
        find.text(
          'This application uses Discogs\' API but is not affiliated with, sponsored or endorsed by Discogs. \'Discogs\' is a trademark of Zink Media, LLC.',
        ),
        findsOneWidget,
      );

      // Close dialog
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Verify dialog is closed
      expect(find.byType(AlertDialog), findsNothing);
    },
  );
}
