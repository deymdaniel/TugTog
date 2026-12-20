import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:tugtog/core/services/app_version_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// Wraps the app root and blocks interaction when `app_config` indicates a
/// mandatory update or active maintenance window.
class ForceUpdateGate extends StatefulWidget {
  const ForceUpdateGate({super.key, required this.child, this.checker});

  final Widget child;
  final Future<AppVersionCheckResult> Function()? checker;

  @override
  State<ForceUpdateGate> createState() => _ForceUpdateGateState();
}

class _ForceUpdateGateState extends State<ForceUpdateGate> {
  AppVersionCheckResult? _blockingResult;

  @override
  void initState() {
    super.initState();
    final isTestEnv =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (widget.checker == null && isTestEnv) {
      return;
    }
    unawaited(_runCheck());
  }

  Future<void> _runCheck() async {
    final result = await (widget.checker ?? AppVersionService.instance.check)();
    if (!mounted) return;
    if (result.isBlocking) {
      setState(() {
        _blockingResult = result;
      });
    }
  }

  Future<void> _openStore(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final blocking = _blockingResult;
    if (blocking == null) {
      return widget.child;
    }

    final isMaintenance = blocking.status == AppVersionStatus.maintenanceMode;
    final storeUri = Uri.tryParse(blocking.storeUrl);
    final canOpenStore =
        !isMaintenance &&
        storeUri != null &&
        storeUri.scheme == 'https' &&
        storeUri.host.isNotEmpty;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isMaintenance
                      ? Icons.build_circle_outlined
                      : Icons.system_update_alt_rounded,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 20),
                Text(
                  isMaintenance ? 'Maintenance in Progress' : 'Update Required',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  blocking.message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (!isMaintenance) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Current: v${blocking.currentVersion}  •  Required: v${blocking.minSupportedVersion}+',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (canOpenStore) ...[
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => unawaited(_openStore(blocking.storeUrl)),
                    child: const Text('Update Now'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
