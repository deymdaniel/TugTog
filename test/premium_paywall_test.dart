import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/screens/premium_paywall_screen.dart';
import 'package:tugtog/theme/app_theme.dart';

void main() {
  testWidgets('PremiumPaywallScreen renders correctly with pro details', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const PremiumPaywallScreen(),
      ),
    );

    // Verify key titles and texts
    expect(find.text('PRO SELLER TIER'), findsOneWidget);
    expect(find.text('TugTog Pro Seller'), findsOneWidget);
    expect(find.text('Supercharge your inventory. Sell faster.'), findsOneWidget);
    expect(find.text('Unlimited Spine OCR Scans'), findsOneWidget);
    expect(find.text('UNLOCK PRO SELLER • ₱149/mo'), findsOneWidget);
    expect(find.text('Cancel and back to scan'), findsOneWidget);
  });
}
