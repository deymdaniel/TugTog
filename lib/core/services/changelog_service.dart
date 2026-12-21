import 'package:hive/hive.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:tugtog/core/logging/app_logger.dart';
import 'package:tugtog/core/services/app_version_service.dart';

/// Supported changelog language keys. Using an enum prevents map key typos.
enum ChangelogLanguage { en }

/// Versioned changelog entries shown once after an app update.
///
/// Add a new top-level semantic version key on each release. This map can
/// later be fetched remotely to fix copy without shipping a new build.
const Map<String, Map<ChangelogLanguage, List<String>>> _defaultChangelog = {
  '1.0.0': {
    ChangelogLanguage.en: [
      'Initial release of TugTog.',
    ],
  },
};

/// Returns all changelog entries strictly newer than [lastSeen] and up to
/// [current] inclusive, so users jumping multiple versions see everything in
/// between. Returns an empty list if either version string is malformed.
List<String> unseenChanges({
  required String lastSeen,
  required String current,
  required ChangelogLanguage language,
  Map<String, Map<ChangelogLanguage, List<String>>> entries = _defaultChangelog,
}) {
  if (AppVersionService.compareVersions(lastSeen, current) == null) {
    return const [];
  }

  final matchingVersions = entries.keys.where((version) {
    final afterLastSeen = AppVersionService.compareVersions(version, lastSeen);
    final upToCurrent = AppVersionService.compareVersions(version, current);
    return afterLastSeen != null &&
        upToCurrent != null &&
        afterLastSeen > 0 &&
        upToCurrent <= 0;
  }).toList();

  matchingVersions.sort((a, b) {
    final cmp = AppVersionService.compareVersions(b, a);
    return cmp ?? 0;
  });

  final result = <String>[];
  for (final version in matchingVersions) {
    final changes = entries[version]?[language];
    if (changes != null) {
      result.addAll(changes);
    }
  }
  return result;
}

/// Result returned by [ChangelogService.initialize] when there are unseen
/// release notes to show.
final class ChangelogPayload {
  const ChangelogPayload({required this.version, required this.changes});

  final String version;
  final List<String> changes;
}

/// Tracks the last app version whose changelog the user has seen and returns
/// unseen entries on launch after an update.
class ChangelogService {
  ChangelogService({
    Map<String, Map<ChangelogLanguage, List<String>>>? entries,
  }) : _entries = entries ?? _defaultChangelog;

  static final ChangelogService instance = ChangelogService();

  static const String _boxName = 'app_prefs';
  static const String _lastSeenKey = 'last_seen_version';

  final Map<String, Map<ChangelogLanguage, List<String>>> _entries;
  String? _currentVersion;
  Box<String>? _box;

  Future<Box<String>> _openBox() async {
    if (_box != null && _box!.isOpen) {
      return _box!;
    }
    _box = await Hive.openBox<String>(_boxName);
    return _box!;
  }

  /// Checks whether unseen changelog entries exist for the current app
  /// version. On first install, saves the current version and returns `null`.
  Future<ChangelogPayload?> initialize({
    ChangelogLanguage language = ChangelogLanguage.en,
    String? currentVersionOverride,
  }) async {
    String current = currentVersionOverride ?? '';
    if (current.isEmpty) {
      try {
        current = (await PackageInfo.fromPlatform()).version;
      } catch (e) {
        AppLogger.warning('Unable to read PackageInfo version: $e');
        return null;
      }
    }
    _currentVersion = current;

    try {
      final box = await _openBox();
      final lastSeen = box.get(_lastSeenKey);

      // First install — nothing to show, save and move on.
      if (lastSeen == null) {
        await box.put(_lastSeenKey, current);
        return null;
      }

      // Already up to date.
      if (lastSeen == current) {
        return null;
      }

      final changes = unseenChanges(
        lastSeen: lastSeen,
        current: current,
        language: language,
        entries: _entries,
      );

      if (changes.isEmpty) {
        await box.put(_lastSeenKey, current);
        return null;
      }

      return ChangelogPayload(version: current, changes: changes);
    } catch (e) {
      AppLogger.warning('Changelog check skipped (fail-open): $e');
      return null;
    }
  }

  /// Persists the current version as seen so the changelog is not shown again
  /// until the next update.
  Future<void> dismiss() async {
    final version = _currentVersion;
    if (version == null) return;

    try {
      final box = await _openBox();
      await box.put(_lastSeenKey, version);
    } catch (e) {
      AppLogger.warning('Failed to persist last_seen_version: $e');
    }
  }
}
