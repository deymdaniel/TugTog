import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/widgets/guest_profile_view.dart';
import 'package:tugtog/widgets/bouncing_button.dart';

void main() {
  testWidgets('GuestProfileView displays initial state components', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      const MaterialApp(
        home: GuestProfileView(),
      ),
    );

    // Verify key guest profile static texts are present.
    expect(find.text('PROFILE'), findsOneWidget);
    expect(find.text('Unlock the full TugTog experience'), findsOneWidget);
    expect(find.byType(BouncingButton), findsOneWidget);
  });
}
