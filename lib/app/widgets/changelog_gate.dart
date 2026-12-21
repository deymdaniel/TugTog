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
