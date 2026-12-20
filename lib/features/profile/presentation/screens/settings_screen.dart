// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:purchases_ui_flutter/purchases_ui_flutter.dart';
import 'package:tugtog/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/services/revenuecat_service.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SETTINGS')),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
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
                onTap: () {},
              ),
              _buildSettingsTile(
                icon: LucideIcons.creditCard,
                title: 'Manage Subscription',
                onTap: () async {
                  if (RevenueCatService.instance.isInitialized) {
                    await RevenueCatUI.presentCustomerCenter();
                  } else {
                    if (context.mounted) {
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
                onTap: () {},
              ),
              _buildSettingsTile(
                icon: LucideIcons.moon,
                title: 'Dark Mode',
                onTap: () {}, // App uses system theme currently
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
                onTap: () {},
              ),
              _buildSettingsTile(
                icon: LucideIcons.fileText,
                title: 'Terms of Service',
                onTap: () {},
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
            onPressed: () => _signOut(context),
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
