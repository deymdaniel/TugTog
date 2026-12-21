import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:tugtog/core/logging/app_logger.dart';
import 'package:tugtog/core/services/supabase_service.dart';

enum AppVersionStatus { upToDate, forceUpdateRequired, maintenanceMode }

final class AppVersionCheckResult {
  const AppVersionCheckResult({
    required this.status,
    required this.currentVersion,
    this.minSupportedVersion = '1.0.0',
    this.message = '',
    this.storeUrl = '',
  });

  const AppVersionCheckResult.upToDate({this.currentVersion = '1.0.0'})
    : status = AppVersionStatus.upToDate,
      minSupportedVersion = '1.0.0',
      message = '',
      storeUrl = '';

  final AppVersionStatus status;
  final String currentVersion;
  final String minSupportedVersion;
  final String message;
  final String storeUrl;

  bool get isBlocking => status != AppVersionStatus.upToDate;
}

/// Checks the Supabase `app_config` table for minimum supported app version
/// and maintenance mode. Always fails open on transient network errors so
/// offline launches are never bricked.
class AppVersionService {
  AppVersionService._internal();

  static final AppVersionService instance = AppVersionService._internal();

  /// Compares two semantic version strings using numeric major.minor.patch
  /// ordering. Returns `-1` when [a] < [b], `0` when equal, `1` when [a] > [b],
  /// or `null` when either input is malformed.
  static int? compareVersions(String a, String b) {
    final parsedA = _parseSemver(a);
    final parsedB = _parseSemver(b);
    if (parsedA == null || parsedB == null) {
      return null;
    }
    for (var i = 0; i < 3; i++) {
      if (parsedA[i] < parsedB[i]) return -1;
      if (parsedA[i] > parsedB[i]) return 1;
    }
    return 0;
  }

  /// Returns `true` strictly when [currentVersion] is older than
  /// [minSupportedVersion] using numeric major.minor.patch comparison.
  /// Returns `false` for malformed inputs (fail-open).
  static bool isVersionOutdated(
    String currentVersion,
    String minSupportedVersion,
  ) {
    final cmp = compareVersions(currentVersion, minSupportedVersion);
    return cmp != null && cmp < 0;
  }

  static List<int>? _parseSemver(String raw) {
    final stripped = raw.trim().split('+').first.split('-').first;
    if (stripped.isEmpty) return null;
    final parts = stripped.split('.');
    if (parts.isEmpty || parts.length > 3) return null;

    final parsed = <int>[0, 0, 0];
    for (var i = 0; i < parts.length; i++) {
      final value = int.tryParse(parts[i]);
      if (value == null || value < 0) return null;
      parsed[i] = value;
    }
    return parsed;
  }

  String _resolvePlatform() {
    if (kIsWeb) return 'all';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      _ => 'all',
    };
  }

  Future<AppVersionCheckResult> check({
    String? currentVersionOverride,
    String? platformOverride,
  }) async {
    final platform = platformOverride ?? _resolvePlatform();
    String currentVersion = currentVersionOverride ?? '';
    if (currentVersion.isEmpty) {
      try {
        final info = await PackageInfo.fromPlatform();
        currentVersion = info.version;
      } catch (e) {
        AppLogger.warning('Unable to read PackageInfo version: $e');
        return const AppVersionCheckResult.upToDate();
      }
    }

    try {
      final rows = await SupabaseService.instance.client
          .from('app_config')
          .select()
          .inFilter('platform', [platform, 'all'])
          .timeout(const Duration(seconds: 4));

      if (rows.isEmpty) {
        return AppVersionCheckResult.upToDate(currentVersion: currentVersion);
      }

      Map<String, dynamic>? selected;
      for (final row in rows) {
        if (row['platform'] == platform) {
          selected = row;
          break;
        }
        selected ??= row;
      }
      if (selected == null) {
        return AppVersionCheckResult.upToDate(currentVersion: currentVersion);
      }

      final maintenance = selected['maintenance_mode'] == true;
      final minVersion =
          (selected['min_supported_version'] as String?)?.trim() ?? '1.0.0';
      final message =
          (selected['force_update_message'] as String?)?.trim() ??
          'A new version of TugTog is required to continue.';
      final storeUrl = (selected['store_url'] as String?)?.trim() ?? '';

      if (maintenance) {
        return AppVersionCheckResult(
          status: AppVersionStatus.maintenanceMode,
          currentVersion: currentVersion,
          minSupportedVersion: minVersion,
          message: message.isNotEmpty
              ? message
              : 'TugTog is temporarily down for maintenance. Please try again soon.',
          storeUrl: storeUrl,
        );
      }

      if (isVersionOutdated(currentVersion, minVersion)) {
        return AppVersionCheckResult(
          status: AppVersionStatus.forceUpdateRequired,
          currentVersion: currentVersion,
          minSupportedVersion: minVersion,
          message: message,
          storeUrl: storeUrl,
        );
      }

      return AppVersionCheckResult.upToDate(currentVersion: currentVersion);
    } catch (e) {
      AppLogger.warning('app_config version check skipped (fail-open): $e');
      return AppVersionCheckResult.upToDate(currentVersion: currentVersion);
    }
  }
}
