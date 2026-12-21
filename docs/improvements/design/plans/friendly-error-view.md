# Fix: Show a friendly view when a widget breaks instead of a red screen or empty grey box
> **STATUS: DONE**

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/friendly-error-view
- **Needs new dependency**: none

## Why

When a widget fails to build, Flutter replaces it with a harsh red error screen in debug builds and an empty grey box in release builds. In TugTog, `ErrorWidget.builder` is never set, so any broken screen or card leaves users staring at a blank grey box with no hint of what to do. Installing a custom `FriendlyErrorView` before `runApp` shows a calm, themed "Something went wrong" view in release builds (with no technical text leaked to users), keeps the exception and stack trace visible in debug builds, adapts to both full screens and small slots, and lets you long-press anywhere to copy the error details to the clipboard.

## Where

Every flavor entrypoint (`lib/main.dart`, `lib/main_dev.dart`, `lib/main_prod.dart`, `lib/main_staging.dart`) calls `bootstrap(...)` in `lib/app/bootstrap.dart`. It configures `FlutterError.onError` and `PlatformDispatcher.instance.onError`, then calls `runApp(...)`, without setting `ErrorWidget.builder`.

```dart
// lib/app/bootstrap.dart:22-46 — current
Future<void> bootstrap({AppEnvironment? expectedEnvironment}) async {
  // Validate compile-time environment config before initializing any service.
  final config = EnvConfig.initialize(expectedEnvironment: expectedEnvironment);

  FlutterError.onError = (FlutterErrorDetails details) {
    if (!kReleaseMode) {
      FlutterError.presentError(details);
    }
    AppLogger.error(
      'FlutterError: ${details.exceptionAsString()}',
      error: details.exception,
      stackTrace: details.stack,
      captureInSentry: config.sentryDsn.isEmpty,
    );
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    AppLogger.error(
      'Uncaught platform error',
      error: error,
      stackTrace: stack,
      captureInSentry: config.sentryDsn.isEmpty,
    );
    return true;
  };
```

```dart
// lib/app/bootstrap.dart:129-135 — current
  runApp(
    ProviderScope(
      overrides: [envConfigProvider.overrideWithValue(config)],
      observers: [AppProviderObserver()],
      child: MyApp(envConfig: config),
    ),
  );
```

## The fix

Add `FriendlyErrorView` at `lib/app/widgets/friendly_error_view.dart` (matching the existing app-shell widgets in `lib/app/widgets/flavor_banner.dart` and `lib/app/widgets/force_update_gate.dart`) and register it via `ErrorWidget.builder` inside `bootstrap(...)` before `runApp(...)`.

One TugTog theme detail is handled inside `FriendlyErrorView`: `AppTheme.lightTheme` and `AppTheme.darkTheme` in `lib/app/theme/app_theme.dart` do not set `primaryContainer` or `onPrimaryContainer` on `ColorScheme.light(...)` / `ColorScheme.dark(...)`, so Flutter defaults `primaryContainer` to `primary` (`Color(0xFF8B5CF6)`). Rendering a `cs.primary` badge on a `cs.primaryContainer` background would make the badge invisible. When `cs.primaryContainer == cs.primary`, `FriendlyErrorView` blends `cs.primary` at `0.12` alpha over `cs.surface` for the background and uses `cs.onSurface` for text — matching the soft primary-tinted container look from the article in both light and dark modes while still respecting custom `primaryContainer`/`onPrimaryContainer` values if the theme ever defines them.

Explicit enum names (`MainAxisSize.min`, `MainAxisAlignment.center`) and `// ignore: deprecated_member_use` above `import 'package:flutter/material.dart';` match TugTog's existing widgets such as `lib/app/widgets/flavor_banner.dart` and `lib/shared/widgets/empty_state_view.dart`.

```dart
// lib/app/bootstrap.dart — target addition right after PlatformDispatcher.instance.onError
  ErrorWidget.builder = (FlutterErrorDetails details) =>
      FriendlyErrorView(details: details);
```

## Steps

1. Create `lib/app/widgets/friendly_error_view.dart` with the following exact contents:

```dart
import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Friendly replacement for Flutter's red error screen, installed via
/// [ErrorWidget.builder]. Release builds show no technical details; debug
/// builds add the exception and stack trace. A long press anywhere copies
/// the details to the clipboard.
///
/// Adapts to the space the broken widget occupied: a full layout when there
/// is room, an icon-only badge inside small slots.
class FriendlyErrorView extends StatefulWidget {
  const FriendlyErrorView({
    super.key,
    required this.details,
  });

  final FlutterErrorDetails details;

  @override
  State<FriendlyErrorView> createState() => _FriendlyErrorViewState();
}

class _FriendlyErrorViewState extends State<FriendlyErrorView> {
  Timer? _timer;
  bool _copied = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    HapticFeedback.mediumImpact();

    await Clipboard.setData(
      ClipboardData(
        text:
            '${widget.details.exceptionAsString()}\n\n${widget.details.stack}',
      ),
    );

    if (!mounted) return;

    setState(() => _copied = true);

    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final bool hasDistinctContainer = cs.primaryContainer != cs.primary;
    final Color backgroundColor = hasDistinctContainer
        ? cs.primaryContainer
        : Color.alphaBlend(cs.primary.withValues(alpha: 0.12), cs.surface);
    final Color foregroundColor =
        hasDistinctContainer ? cs.onPrimaryContainer : cs.onSurface;

    // The view can land anywhere in the tree, including where no Material or
    // Directionality ancestor exists, so it provides its own. The transparent
    // Material also prevents the yellow "missing Material" text underlines.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          container: true,
          label: 'Something went wrong. Restarting the app should fix it.',
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: _copy,
              child: LayoutBuilder(
                builder: (context, c) {
                  final bool full =
                      c.maxHeight.isFinite &&
                      c.maxHeight >= 320 &&
                      c.maxWidth.isFinite &&
                      c.maxWidth >= 300;

                  // Only fill bounded axes; under unbounded constraints
                  // (lists, FittedBox) the view sizes to its content.
                  return Container(
                    width: c.hasBoundedWidth ? c.maxWidth : null,
                    height: c.hasBoundedHeight ? c.maxHeight : null,
                    decoration: BoxDecoration(
                      color: backgroundColor,
                      borderRadius: BorderRadius.circular(full ? 0 : 28),
                    ),
                    child: full
                        ? _FullView(
                            details: widget.details,
                            copied: _copied,
                            foregroundColor: foregroundColor,
                          )
                        : _CompactView(
                            details: widget.details,
                            copied: _copied,
                            foregroundColor: foregroundColor,
                          ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FullView extends StatelessWidget {
  const _FullView({
    required this.details,
    required this.copied,
    required this.foregroundColor,
  });

  final FlutterErrorDetails details;
  final bool copied;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    final TextTheme tt = Theme.of(context).textTheme;

    final Widget header = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Badge(
          size: 104,
          copied: copied,
        ),
        const SizedBox(height: 24),
        Text(
          'Something went wrong',
          textAlign: TextAlign.center,
          style: tt.titleLarge?.copyWith(
            color: foregroundColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Restarting the app should fix it.',
          textAlign: TextAlign.center,
          style: tt.bodyMedium?.copyWith(
            color: foregroundColor.withValues(alpha: 0.75),
          ),
        ),
      ],
    );

    // Centered while the content fits, scrollable once it doesn't: the
    // sliver forces the child to at least viewport height, and the centered
    // column simply grows past it when the debug stack trace is long.
    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            // Clear the status bar and home indicator; the view has no
            // Scaffold or SafeArea above it (and possibly no MediaQuery).
            padding: EdgeInsets.fromLTRB(
              32,
              (MediaQuery.maybePaddingOf(context)?.top ?? 0) + 32,
              32,
              (MediaQuery.maybePaddingOf(context)?.bottom ?? 0) + 32,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                header,
                if (kDebugMode) ...[
                  const SizedBox(height: 32),
                  _DebugText(
                    '${details.exceptionAsString()}\n\n${details.stack}',
                    color: foregroundColor,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CompactView extends StatelessWidget {
  const _CompactView({
    required this.details,
    required this.copied,
    required this.foregroundColor,
  });

  final FlutterErrorDetails details;
  final bool copied;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Badge(
                size: 48,
                copied: copied,
              ),
              if (kDebugMode) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: 240,
                  child: _DebugText(
                    details.exceptionAsString(),
                    color: foregroundColor,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The badge briefly swaps its "!" for a check after the hidden long-press
/// copy gesture, so regular users never see a hint.
class _Badge extends StatelessWidget {
  const _Badge({
    required this.size,
    required this.copied,
  });

  final double size;
  final bool copied;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;

    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        color: cs.primary,
        // A soft flower built with the SDK's StarBorder, so this file needs
        // no shape package.
        shape: const StarBorder(
          points: 12,
          innerRadiusRatio: 0.8,
          pointRounding: 0.7,
          valleyRounding: 0.3,
        ),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: Icon(
          copied ? Icons.check_rounded : Icons.priority_high_rounded,
          key: ValueKey<bool>(copied),
          color: cs.onPrimary,
          size: size * 0.4,
        ),
      ),
    );
  }
}

/// Exception text shown only in debug builds.
class _DebugText extends StatelessWidget {
  const _DebugText(
    this.text, {
    required this.color,
    this.maxLines,
    this.textAlign,
  });

  final String text;
  final Color color;
  final int? maxLines;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: maxLines,
      textAlign: textAlign,
      overflow: maxLines == null ? TextOverflow.fade : TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: 'monospace',
        fontFamilyFallback: const ['Menlo', 'Courier'],
        fontSize: 12,
        color: color.withValues(alpha: 0.6),
      ),
    );
  }
}
```

2. In `lib/app/bootstrap.dart`, add the import for `FriendlyErrorView`:

```dart
// Replace this:
import 'package:tugtog/app/app.dart';
import 'package:tugtog/app/providers/app_providers.dart';
import 'package:tugtog/core/config/env_config.dart';

// With this:
import 'package:tugtog/app/app.dart';
import 'package:tugtog/app/providers/app_providers.dart';
import 'package:tugtog/app/widgets/friendly_error_view.dart';
import 'package:tugtog/core/config/env_config.dart';
```

3. In `lib/app/bootstrap.dart`, set `ErrorWidget.builder` right after `PlatformDispatcher.instance.onError` (before `SentryFlutter.init` and `runApp`):

```dart
// Replace this:
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    AppLogger.error(
      'Uncaught platform error',
      error: error,
      stackTrace: stack,
      captureInSentry: config.sentryDsn.isEmpty,
    );
    return true;
  };

  if (config.sentryDsn.isNotEmpty) {

// With this:
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    AppLogger.error(
      'Uncaught platform error',
      error: error,
      stackTrace: stack,
      captureInSentry: config.sentryDsn.isEmpty,
    );
    return true;
  };

  ErrorWidget.builder = (FlutterErrorDetails details) =>
      FriendlyErrorView(details: details);

  if (config.sentryDsn.isNotEmpty) {
```

## Check it

`dart analyze` exits clean.

Run these file-scoped checks:

- `grep -c "ErrorWidget.builder" lib/app/bootstrap.dart` → `1`
- `grep -c "FriendlyErrorView" lib/app/bootstrap.dart` → `2`
- `grep -c "class FriendlyErrorView" lib/app/widgets/friendly_error_view.dart` → `1`
- `grep -c "onLongPress: _copy" lib/app/widgets/friendly_error_view.dart` → `1`
- `grep -c "if (kDebugMode)" lib/app/widgets/friendly_error_view.dart` → `2`
- `grep -c "StarBorder(" lib/app/widgets/friendly_error_view.dart` → `1`

## Don't touch

- `lib/app/theme/app_theme.dart` and `lib/core/theme/app_colors.dart` — changing `ColorScheme.primaryContainer` globally could alter unrelated Material 3 widgets across the app.
- `lib/main.dart`, `lib/main_dev.dart`, `lib/main_prod.dart`, `lib/main_staging.dart` — all four delegate straight to `bootstrap(...)` in `lib/app/bootstrap.dart`, so they inherit `ErrorWidget.builder` automatically.
- `lib/shared/widgets/empty_state_view.dart` — unrelated empty-list UI, not a build-error fallback.
- `lib/app/bootstrap.dart`'s `FlutterError.onError`, `PlatformDispatcher.instance.onError`, and `SentryFlutter.init` logic — keep error reporting and Sentry redaction untouched.
- No new dependencies (everything uses the Flutter SDK).
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code in `lib/app/bootstrap.dart` doesn't match the quoted excerpts in "Where" (the codebase moved on since this plan was written).
- The fix seems to require touching anything in "Don't touch".
- A check fails twice.

## When you're done

Tell the developer, in two or three sentences, what's different in the app now and one place to open to see it. Not a list of files, the steps already have those.
