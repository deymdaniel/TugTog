// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:tugtog/app/theme/app_theme.dart';

void main() {
  Map<String, dynamic> mockProfile = {
    'full_name': 'Juan Dela Cruz',
    'bio': 'Vinyl collector from Manila',
    'phone': '09171234567',
    'shipping_address': {
      'street': '123 Chino Roces Ave',
      'city': 'Makati',
      'province': 'Metro Manila',
      'postal_code': '1234',
      'region': 'NCR',
      'latitude': 14.5524,
      'longitude': 121.0250,
    },
  };

  testWidgets(
    'EditProfileScreen renders fields and validation blocks invalid phones',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1000, 1500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      bool saveCalled = false;
      String savedPhone = '';

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: EditProfileScreen(
              fetchProfileOverride: () async => mockProfile,
              saveProfileOverride:
                  (fullName, bio, phone, shippingAddress) async {
                    saveCalled = true;
                    savedPhone = phone;
                  },
            ),
          ),
        ),
      );

      // Verify initial load spinner
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(); // Start fetching
      await tester.pump(const Duration(milliseconds: 100)); // Finish future

      // Verify fields populated
      expect(find.text('Juan Dela Cruz'), findsOneWidget);
      expect(find.text('Vinyl collector from Manila'), findsOneWidget);
      expect(find.text('09171234567'), findsOneWidget);
      expect(find.text('123 Chino Roces Ave'), findsOneWidget);
      expect(find.text('Makati'), findsOneWidget);

      // Enter invalid phone
      final phoneField = find.widgetWithText(
        TextFormField,
        'MOBILE PHONE NUMBER',
      );
      expect(phoneField, findsOneWidget);

      await tester.enterText(phoneField, '12345'); // Invalid length/format
      await tester.pump();

      // Trigger save
      final saveButton = find.text('SAVE PROFILE');
      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();
      await tester.tap(saveButton);
      await tester.pump();

      // Verify phone validation error is visible
      expect(
        find.text('Enter valid PH number (09xxxxxxxx or +639xxxxxxxx)'),
        findsOneWidget,
      );
      expect(saveCalled, isFalse);

      // Enter valid phone format
      await tester.enterText(phoneField, '09187654321');
      await tester.pump();

      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();
      await tester.tap(saveButton);
      await tester.pump();

      // Verify override was called with valid phone
      expect(saveCalled, isTrue);
      expect(savedPhone, equals('09187654321'));
    },
  );

  testWidgets('EditProfileScreen automatically maps region from province', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    Map<String, dynamic>? savedShippingAddress;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: EditProfileScreen(
            fetchProfileOverride: () async => mockProfile,
            saveProfileOverride: (fullName, bio, phone, shippingAddress) async {
              savedShippingAddress = shippingAddress;
            },
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final provinceField = find.widgetWithText(TextFormField, 'PROVINCE');
    expect(provinceField, findsOneWidget);

    await tester.enterText(provinceField, 'Cebu Province');
    await tester.pump();

    final saveButton = find.text('SAVE PROFILE');
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pump();

    expect(savedShippingAddress, isNotNull);
    expect(savedShippingAddress!['region'], equals('Visayas'));
  });
}
