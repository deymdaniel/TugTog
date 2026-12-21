// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:purchases_ui_flutter/purchases_ui_flutter.dart';
import 'package:tugtog/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:tugtog/core/services/revenuecat_service.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:tugtog/shared/widgets/forgot_password_sheet.dart';
import 'package:tugtog/shared/widgets/spring_bottom_sheet.dart';
import 'package:tugtog/shared/widgets/version_indicator.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context) async {
    try {
      await SupabaseService.instance.client.auth.signOut();
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {}
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log Out?'),
        content: const Text(
          'Are you sure you want to sign out of your TugTog account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text(
              'Log Out',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await _signOut(context);
    }
  }

  void _showInfoSheet(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String body,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showSpringBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color:
                          (isDark ? AppColors.darkPrimary : AppColors.primary)
                              .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                body,
                style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                  height: 1.5,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 24),
              if (actionLabel != null && onAction != null) ...[
                BouncingButton(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    onAction();
                  },
                  child: Text(actionLabel),
                ),
                const SizedBox(height: 8),
              ],
              TextButton(
                onPressed: () => Navigator.pop(sheetContext),
                style: TextButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                ),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SETTINGS')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16.0).copyWith(
              bottom: BottomPadding.of(context),
            ),
            children: [
              _buildSettingsSection(
                context: context,
                title: 'Account',
                children: [
                  _buildSettingsTile(
                    icon: LucideIcons.user,
                    title: 'Edit Profile',
                    onTap: () async {
                      final result = await Navigator.of(context).push<bool>(
                        MaterialPageRoute<bool>(
                          builder: (_) => const EditProfileScreen(),
                        ),
                      );
                      if (result == true && context.mounted) {
                        Navigator.of(context).pop(true);
                      }
                    },
                  ),
                  _buildSettingsTile(
                    icon: LucideIcons.shield,
                    title: 'Security',
                    onTap: () {
                      String? email;
                      try {
                        email = SupabaseService
                            .instance
                            .client
                            .auth
                            .currentUser
                            ?.email;
                      } catch (_) {}
                      _showInfoSheet(
                        context,
                        icon: LucideIcons.shield,
                        title: 'Account Security',
                        body: email != null
                            ? 'Signed in as $email. Your session is protected by Supabase Auth and encrypted transport. You can reset your password anytime using a 6-digit email recovery code.'
                            : 'Your TugTog account is protected with email verification and encrypted sessions. Sign in to manage password recovery.',
                        actionLabel: email != null ? 'Reset Password' : null,
                        onAction: email != null
                            ? () => ForgotPasswordSheet.show(
                                context,
                                initialEmail: email,
                              )
                            : null,
                      );
                    },
                  ),
                  _buildSettingsTile(
                    icon: LucideIcons.creditCard,
                    title: 'Manage Subscription',
                    onTap: () async {
                      if (RevenueCatService.instance.isInitialized) {
                        await RevenueCatUI.presentCustomerCenter();
                      } else {
                        if (context.mounted) {
                          HapticsHelper.warning();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Subscription management is unavailable in mockup mode.',
                              ),
                            ),
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _buildSettingsSection(
                context: context,
                title: 'Preferences',
                children: [
                  _buildSettingsTile(
                    icon: LucideIcons.bell,
                    title: 'Notifications',
                    onTap: () {
                      _showInfoSheet(
                        context,
                        icon: LucideIcons.bell,
                        title: 'Notifications',
                        body:
                            'TugTog sends real-time updates for escrow payments, shipping milestones, counter-offers, and watchlist matches. You can adjust system alert banners and badges in your device Settings.',
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _buildSettingsSection(
                context: context,
                title: 'Support',
                children: [
                  _buildSettingsTile(
                    icon: LucideIcons.helpCircle,
                    title: 'Help Center',
                    onTap: () {
                      _showInfoSheet(
                        context,
                        icon: LucideIcons.helpCircle,
                        title: 'TugTog Help Center',
                        body:
                            'Every purchase is backed by TugTog Escrow. Funds are held safely until delivery is confirmed.\n\n'
                            '• Grading: Follow Goldmine standards (M, NM, VG+, VG, G+) accurately.\n'
                            '• Disputes: Record a continuous unboxing video within 48 hours of delivery.\n'
                            '• Support: Reach us at support@tugtog.app for order assistance.',
                      );
                    },
                  ),
                  _buildSettingsTile(
                    icon: LucideIcons.fileText,
                    title: 'Terms of Service',
                    onTap: () {
                      _showInfoSheet(
                        context,
                        icon: LucideIcons.fileText,
                        title: 'Terms of Service',
                        body:
                            'By buying or selling on TugTog, you agree to list only authentic physical media, grade records honestly under Goldmine standards, and complete all transactions through TugTog Escrow. Off-platform payments void buyer and seller protection.',
                      );
                    },
                  ),
                  _buildSettingsTile(
                    icon: LucideIcons.info,
                    title: 'Discogs Data Attribution',
                    onTap: () {
                      showDialog<void>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('DISCOGS LEGAL NOTICE'),
                          content: const Text(
                            'This application uses Discogs\' API but is not affiliated with, sponsored or endorsed by Discogs. \'Discogs\' is a trademark of Zink Media, LLC.',
                            style: TextStyle(fontSize: 13, height: 1.4),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('OK'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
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
              const SizedBox(height: 16),
              const Center(child: VersionIndicator()),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsSection({
    required BuildContext context,
    required String title,
    required List<Widget> children,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
        ),
        Card(
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: isDark ? Colors.white10 : Colors.black12),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, size: 20),
      title: Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      trailing: const Icon(LucideIcons.chevronRight, size: 16),
      onTap: onTap,
    );
  }
}
