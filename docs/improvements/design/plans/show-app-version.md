# Fix: Users can't see which app version and build they're running

> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/show-app-version
- **Needs new dependency**: none (`package_info_plus: ^10.2.2` is already in `pubspec.yaml:35`; TugTog does not use Shorebird, so no Shorebird package is added)

## Why

When a user or QA tester reports a bug in TugTog, the first question is which version and build they're on, and there is no screen in the app that answers it. Right now, `package_info_plus` is only used behind the scenes by `AppVersionService` to check Supabase for a mandatory update, and `ForceUpdateGate` only shows the version string (without a build number) when the app is locked out. Adding a subtle `VersionIndicator` at the bottom of the Settings screen gives users and QA a quiet, always-reachable readout of the app name, version, and build number.

## Where

There is **1** affected location where users expect to find the app version (a full sweep of `lib/` confirmed no other settings/about page exists and no screen displays `buildNumber` or `appName`).

```dart
// lib/features/profile/presentation/screens/settings_screen.dart:304-326 — current
              const SizedBox(height: 32),
              BouncingButton(
                onPressed: () => _confirmSignOut(context),
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.logOut, color: Colors.white, size: 18),
                    SizedBox(width: 8),
                    Text(
                      'LOG OUT',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 48),
            ],
          ),
```

## The fix

Add the article's drop-in `VersionIndicator` widget as a shared widget in `lib/shared/widgets/version_indicator.dart`, adapted to TugTog (which uses `package_info_plus` and does **not** use Shorebird, so the `ShorebirdUpdater().readCurrentPatch()` branch is omitted). Place it centered below the **LOG OUT** button at the bottom of `SettingsScreen`.

```dart
// target — lib/shared/widgets/version_indicator.dart
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

class VersionIndicator extends StatefulWidget {
  const VersionIndicator({super.key});

  @override
  State<VersionIndicator> createState() => _VersionIndicatorState();
}

class _VersionIndicatorState extends State<VersionIndicator> {
  String? _label;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final PackageInfo info = await PackageInfo.fromPlatform();
      if (!mounted) return;

      setState(() {
        _label = '${info.appName} ${info.version} (${info.buildNumber})';
      });
    } catch (_) {
      // Leave _label null so the widget stays hidden when platform info is unavailable.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_label == null) {
      return const SizedBox.shrink();
    }

    return Text(
      _label!,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: Colors.grey.shade500,
      ),
    );
  }
}
```

Key details preserved from the article:
- Shows the **build number** in parentheses alongside `appName` and `version`: `'${info.appName} ${info.version} (${info.buildNumber})'`.
- Omits Shorebird patch display because `shorebird` is not in `pubspec.yaml` and no `shorebird.yaml` exists in the repo.
- Uses `fontSize: 12`, `FontWeight.w500`, `FontFeature.tabularFigures()`, and `Colors.grey.shade500` so the line stays quiet and legible in both light and dark modes.
- Returns `const SizedBox.shrink()` while loading or if `PackageInfo.fromPlatform()` fails (for example, in widget tests that don't mock the platform channel).

Match how TugTog structures shared widgets under `lib/shared/widgets/` and `SettingsScreen` imports under `lib/features/profile/presentation/screens/settings_screen.dart` (which already uses `// ignore: deprecated_member_use` before `import 'package:flutter/material.dart';`).

## Steps

1. Create `lib/shared/widgets/version_indicator.dart` with the following exact contents:

```dart
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

class VersionIndicator extends StatefulWidget {
  const VersionIndicator({super.key});

  @override
  State<VersionIndicator> createState() => _VersionIndicatorState();
}

class _VersionIndicatorState extends State<VersionIndicator> {
  String? _label;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final PackageInfo info = await PackageInfo.fromPlatform();
      if (!mounted) return;

      setState(() {
        _label = '${info.appName} ${info.version} (${info.buildNumber})';
      });
    } catch (_) {
      // Leave _label null so the widget stays hidden when platform info is unavailable.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_label == null) {
      return const SizedBox.shrink();
    }

    return Text(
      _label!,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: Colors.grey.shade500,
      ),
    );
  }
}
```

2. Edit `lib/features/profile/presentation/screens/settings_screen.dart` to import `VersionIndicator`.

Replace:
```dart
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:tugtog/shared/widgets/forgot_password_sheet.dart';
```

With:
```dart
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:tugtog/shared/widgets/forgot_password_sheet.dart';
import 'package:tugtog/shared/widgets/version_indicator.dart';
```

3. Edit `lib/features/profile/presentation/screens/settings_screen.dart` to render `const Center(child: VersionIndicator())` at the bottom of the `ListView`, below the **LOG OUT** button.

Replace:
```dart
                    Text(
                      'LOG OUT',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 48),
            ],
          ),
```

With:
```dart
                    Text(
                      'LOG OUT',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Center(child: VersionIndicator()),
              const SizedBox(height: 32),
            ],
          ),
```

## Check it

- `dart analyze` exits clean (0 errors, 0 warnings).
- `grep -c "PackageInfo.fromPlatform()" lib/shared/widgets/version_indicator.dart` → `1`
- `grep -c "info.buildNumber" lib/shared/widgets/version_indicator.dart` → `1`
- `grep -c "FontFeature.tabularFigures()" lib/shared/widgets/version_indicator.dart` → `1`
- `grep -c "VersionIndicator" lib/features/profile/presentation/screens/settings_screen.dart` → `1`
- `grep -c "version_indicator.dart" lib/features/profile/presentation/screens/settings_screen.dart` → `1`
- `grep -c "const SizedBox(height: 48)," lib/features/profile/presentation/screens/settings_screen.dart` → `0`

## Don't touch

- `lib/core/services/app_version_service.dart` — handles backend `app_config` minimum-version comparison and maintenance mode; unrelated to displaying the version in Settings.
- `lib/app/widgets/force_update_gate.dart` — blocking screen shown only when a force update or maintenance window is active; out of scope for this fix.
- `lib/features/profile/presentation/screens/profile_screen.dart` — only navigates to `SettingsScreen`; version belongs at the bottom of Settings.
- `pubspec.yaml` — `package_info_plus: ^10.2.2` is already installed, and TugTog does not use Shorebird.
- No new dependencies unless declared in the header.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, that the app now shows the app name, version, and build number in a subtle line below the **LOG OUT** button in Settings, so users and QA can check which build they're running at any time. Point them to **Profile → Settings** and scroll to the very bottom to see it.
