import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/utils/device_performance.dart';

void main() {
  group('DevicePerformance Tests', () {
    test('detects low performance Android devices (SDK <= 28)', () {
      expect(
        DevicePerformance.checkIsLowPerformance(
          operatingSystem: 'android',
          osVersion: 'Android SDK 28',
        ),
        isTrue,
      );
      
      expect(
        DevicePerformance.checkIsLowPerformance(
          operatingSystem: 'android',
          osVersion: 'Android SDK 29',
        ),
        isFalse,
      );
      
      expect(
        DevicePerformance.checkIsLowPerformance(
          operatingSystem: 'android',
          osVersion: '30 (SDK 30)',
        ),
        isFalse,
      );
    });

    test('detects low performance iOS devices (iOS version < 16)', () {
      expect(
        DevicePerformance.checkIsLowPerformance(
          operatingSystem: 'ios',
          osVersion: '15.4.1',
        ),
        isTrue,
      );
      
      expect(
        DevicePerformance.checkIsLowPerformance(
          operatingSystem: 'ios',
          osVersion: '16.2.0',
        ),
        isFalse,
      );
    });

    test('respects manual force override setting', () {
      DevicePerformance.setForceLowPerformance(true);
      expect(DevicePerformance.isLowPerformanceDevice, isTrue);
      
      DevicePerformance.setForceLowPerformance(false);
      // Should fall back to host device detection, which is false in test environments
      expect(DevicePerformance.isLowPerformanceDevice, isFalse);
    });
  });
}
