import 'dart:io' show Platform;

class DevicePerformance {
  static bool? _forceLowPerformance;

  /// Sets a manual override for testing and debugging low-performance layouts.
  static void setForceLowPerformance(bool? force) {
    _forceLowPerformance = force;
  }

  /// Evaluates whether the host device runs on older or budget hardware specifications.
  static bool get isLowPerformanceDevice {
    if (_forceLowPerformance != null) {
      return _forceLowPerformance!;
    }

    try {
      return checkIsLowPerformance(
        operatingSystem: Platform.operatingSystem,
        osVersion: Platform.operatingSystemVersion,
      );
    } catch (_) {
      return false;
    }
  }

  /// Checks performance eligibility based on platform names and version strings.
  static bool checkIsLowPerformance({
    required String operatingSystem,
    required String osVersion,
  }) {
    final os = operatingSystem.toLowerCase();

    if (os == 'android') {
      // Find the SDK level number (e.g., "SDK 28", "28 (SDK 28)", "SDK 30")
      final match = RegExp(r'SDK\s+(\d+)').firstMatch(osVersion);
      if (match != null) {
        final sdk = int.tryParse(match.group(1) ?? '');
        if (sdk != null && sdk <= 28) {
          return true; // Android 9/Pie (SDK 28) or older is flagged as low performance
        }
      }
    } else if (os == 'ios') {
      // iOS operatingSystemVersion is typically just the numeric version e.g. "15.4.1"
      final cleanVersion = osVersion.trim();
      final firstDot = cleanVersion.indexOf('.');
      final majorStr = firstDot != -1
          ? cleanVersion.substring(0, firstDot)
          : cleanVersion;
      final major = int.tryParse(majorStr);
      if (major != null && major < 16) {
        return true; // iOS < 16 is flagged as low performance
      }
    }

    return false;
  }
}
