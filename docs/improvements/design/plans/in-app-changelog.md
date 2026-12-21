# Fix: Users see nothing about what changed after updating the app
> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if" happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/in-app-changelog
- **Needs new dependency**: none (`package_info_plus: ^10.2.2` and `hive_flutter: ^1.1.0` are already in `pubspec.yaml`, and `lib/core/services/app_version_service.dart` already implements numeric major.minor.patch semver parsing)

## Why

After an app update, TugTog opens straight to the marketplace feed with no hint of what changed. Shipped features, bug fixes, and improvements requested by users go completely unnoticed because a full-app search for `changelog`, `whats_new`, `whatsNew`, `release_notes`, `last_seen_version`, and `version_history` in `lib/` returns zero matches. Showing a concise "What's New" sheet on the first launch after an update (and skipping it on first install) lets users immediately see what improved without forcing them to dig through settings.

## Where

1. `lib/app/app.dart:93` — `MainNavigationScreen` is mounted directly inside `ForceUpdateGate` with no post-update changelog gate:

```dart
// lib/app/app.dart:93 — current
      home: const ForceUpdateGate(child: MainNavigationScreen()),
```

2. `lib/core/services/app_version_service.dart:44-73` — semver parsing is private inside `AppVersionService`, so only `isVersionOutdated` exists and no reusable comparator is exposed for checking `lastSeen < entry <= current`:

```dart
// lib/core/services/app_version_service.dart:44-73 — current
  static bool isVersionOutdated(
    String currentVersion,
    String minSupportedVersion,
  ) {
    final current = _parseSemver(currentVersion);
    final minimum = _parseSemver(minSupportedVersion);
    if (current == null || minimum == null) {
      return false;
    }
    for (var i = 0; i < 3; i++) {
      if (current[i] < minimum[i]) return true;
      if (current[i] > minimum[i]) return false;
    }
    return false;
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
```

## The fix

This adapts the article's exact flow to TugTog's existing stack (zero new dependencies):

- **Article piece → TugTog equivalent**:
  - Versioned `Map<String, Map<Language, List<String>>>` → `enum ChangelogLanguage { en }` + `const Map<String, Map<ChangelogLanguage, List<String>>> _defaultChangelog` in `lib/core/services/changelog_service.dart`. (Can be fetched remotely later to fix copy without shipping a new build.)
  - `pub_semver` comparison → `AppVersionService.compareVersions(a, b)` reusing the existing `_parseSemver` helper in `lib/core/services/app_version_service.dart`.
  - `package_info_plus` → already installed `package_info_plus: ^10.2.2`.
  - `shared_preferences` → already installed `hive` (`Hive.openBox<String>('app_prefs')`, matching how `lib/features/marketplace/data/feed_cache_service.dart` persists local state with Hive).
  - `Cubit` → `ChangelogService` + `ChangelogGate` (`StatefulWidget`), matching TugTog's existing `AppVersionService` + `ForceUpdateGate` pattern in `lib/app/widgets/force_update_gate.dart`.
  - Modal popup on app open → `ChangelogSheet.show(...)` (`showModalBottomSheet<void>`), styled like `lib/shared/widgets/forgot_password_sheet.dart` with `AppColors.glassFill(context)` / `AppColors.glassBorder(context)` and `LucideIcons.sparkles`.

Key behavioral rules from the article:
1. If `last_seen_version` is `null` (first install), save the current version and do **not** show the changelog.
2. If `last_seen_version == current`, do nothing.
3. If the user jumped multiple versions (e.g. `1.0.0` → `1.3.0`), collect every entry where `entryVersion > lastSeenVersion && entryVersion <= currentVersion` in descending version order so nothing in between is skipped.
4. If no unseen entries exist for the version jump, save the current version silently and do nothing.
5. Call `dismiss()` when the sheet closes (button tap, barrier tap, or swipe down) so `last_seen_version` is persisted to `current`.
6. Place `ChangelogGate` **inside** `ForceUpdateGate` so the sheet never appears over a maintenance or mandatory-update screen.
7. Skip automatic initialization when `!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')` and no test override is passed (matching `ForceUpdateGate`).

## Steps

### Step 1: Expose `compareVersions` in `lib/core/services/app_version_service.dart`

Replace lines 44–58 in `lib/core/services/app_version_service.dart` with a public `compareVersions` helper and call it from `isVersionOutdated`:

```dart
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
```

### Step 2: Create `lib/core/services/changelog_service.dart`

Create `lib/core/services/changelog_service.dart` with this exact content:

```dart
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
```

### Step 3: Create `lib/shared/widgets/changelog_sheet.dart`

Create `lib/shared/widgets/changelog_sheet.dart` matching TugTog's modal bottom sheet styling (`ForgotPasswordSheet` uses `isScrollControlled: true`, `backgroundColor: Colors.transparent`, a 40×4 drag handle, circular icon badge using `AppColors.primary` / `AppColors.darkPrimary` at alpha 0.1, bold 22pt centered title, and `AppColors.glassFill(context)` / `AppColors.glassBorder(context)`):

```dart
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/app/theme/app_theme.dart';
import 'package:tugtog/core/theme/app_colors.dart';

/// Modal bottom sheet displaying unseen release notes after an app update.
class ChangelogSheet extends StatelessWidget {
  const ChangelogSheet({
    super.key,
    required this.version,
    required this.changes,
  });

  final String version;
  final List<String> changes;

  static Future<void> show(
    BuildContext context, {
    required String version,
    required List<String> changes,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChangelogSheet(version: version, changes: changes),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? AppColors.darkPrimary : AppColors.primary;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: BoxDecoration(
          color: AppColors.glassFill(context, alpha: 0.96),
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppTheme.borderRadius + 8),
          ),
          border: Border.all(color: AppColors.glassBorder(context)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Center(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(LucideIcons.sparkles, size: 32, color: accent),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              "What's New",
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w900,
                fontSize: 22,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Version $version',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: changes.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          changes[index],
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Got it'),
            ),
          ],
        ),
      ),
    );
  }
}
```

### Step 4: Create `lib/app/widgets/changelog_gate.dart`

Create `lib/app/widgets/changelog_gate.dart` mirroring `lib/app/widgets/force_update_gate.dart`:

```dart
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:tugtog/core/services/changelog_service.dart';
import 'package:tugtog/shared/widgets/changelog_sheet.dart';

/// Checks for unseen changelog entries on app open and presents
/// [ChangelogSheet] once after an update.
class ChangelogGate extends StatefulWidget {
  const ChangelogGate({
    super.key,
    required this.child,
    this.loader,
    this.onDismiss,
  });

  final Widget child;
  final Future<ChangelogPayload?> Function()? loader;
  final Future<void> Function()? onDismiss;

  @override
  State<ChangelogGate> createState() => _ChangelogGateState();
}

class _ChangelogGateState extends State<ChangelogGate> {
  @override
  void initState() {
    super.initState();
    final isTestEnv =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (widget.loader == null && isTestEnv) {
      return;
    }
    unawaited(_checkAndShow());
  }

  Future<void> _checkAndShow() async {
    final payload = await (widget.loader ?? ChangelogService.instance.initialize)();
    if (!mounted || payload == null || payload.changes.isEmpty) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ChangelogSheet.show(
        context,
        version: payload.version,
        changes: payload.changes,
      );
      await (widget.onDismiss ?? ChangelogService.instance.dismiss)();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
```

### Step 5: Wire `ChangelogGate` into `lib/app/app.dart`

1. Add the import next to the existing `force_update_gate.dart` import:

```dart
import 'package:tugtog/app/widgets/changelog_gate.dart';
```

2. Replace line 93:

```dart
      home: const ForceUpdateGate(child: MainNavigationScreen()),
```

with:

```dart
      home: const ForceUpdateGate(
        child: ChangelogGate(child: MainNavigationScreen()),
      ),
```

## Check it

- `dart analyze` exits clean (no errors or warnings).
- `grep -c "static int? compareVersions" lib/core/services/app_version_service.dart` → `1`
- `grep -c "last_seen_version" lib/core/services/changelog_service.dart` → at least `1`
- `grep -c "ChangelogSheet" lib/shared/widgets/changelog_sheet.dart` → at least `1`
- `grep -c "ChangelogGate" lib/app/widgets/changelog_gate.dart` → at least `1`
- `grep -c "ChangelogGate" lib/app/app.dart` → `1`

## Don't touch

- `pubspec.yaml` and `pubspec.lock` — no new dependencies are needed.
- `lib/app/widgets/force_update_gate.dart` — mandatory updates and maintenance mode are separate from post-update release notes.
- `lib/app/presentation/main_navigation_screen.dart` — `ChangelogGate` wraps it from `lib/app/app.dart` so tab navigation code stays clean.
- `lib/features/profile/presentation/screens/settings_screen.dart` — the rule is specifically about showing what's new automatically after an update, not adding a hidden settings page.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- `lib/app/app.dart:93` or `lib/core/services/app_version_service.dart:44-73` no longer matches the quoted excerpts in "Where".
- The fix appears to require editing any file listed in "Don't touch" or adding a new package to `pubspec.yaml`.
- Any check in "Check it" fails twice.

## When you're done

Tell the developer, in two or three sentences, that TugTog now automatically saves the current version on first install and shows a "What's New" sheet once after every future app update (including every version skipped during a multi-version jump), and that they can inspect or add release notes in `lib/core/services/changelog_service.dart` and see the sheet on launch after bumping `last_seen_version` in local storage to an older version.
