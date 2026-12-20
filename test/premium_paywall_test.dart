// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/screens/premium_paywall_screen.dart';
import 'package:tugtog/theme/app_theme.dart';

void main() {
  testWidgets('PremiumPaywallScreen renders correctly with pro details', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const PremiumPaywallScreen(),
      ),
    );

    // Verify key titles and texts
    expect(find.text('TUGTOG'), findsOneWidget);
    expect(find.text('PRO'), findsOneWidget);
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('Yearly'), findsOneWidget);
    expect(find.text('Unlock Pro Seller'), findsOneWidget);
    expect(find.text('Restore'), findsOneWidget);
  });
}
