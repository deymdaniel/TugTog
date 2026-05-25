import 'package:flutter/material.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';

class PremiumPaywallScreen extends StatefulWidget {
  const PremiumPaywallScreen({super.key});

  @override
  State<PremiumPaywallScreen> createState() => _PremiumPaywallScreenState();
}

class _PremiumPaywallScreenState extends State<PremiumPaywallScreen> {
  bool _isUpgrading = false;
  String? _errorMessage;
  String? _successMessage;

  Future<void> _upgradeToPro() async {
    setState(() {
      _isUpgrading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final client = SupabaseService.instance.client;

      // 1. Ensure user is logged in
      if (client.auth.currentUser == null) {
        throw StateError('You must be logged in to upgrade. Start the scanning flow first to auto-login.');
      }

      final userId = client.auth.currentUser!.id;

      // 2. Call the dev helper RPC function to bypass RLS and trigger role update
      await client.rpc('dev_upgrade_user_to_pro', params: {
        'target_user_id': userId,
      });

      setState(() {
        _isUpgrading = false;
        _successMessage = 'UNLOCKED: You are now a Pro Seller!';
      });

      // Navigate back after delay
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) {
          Navigator.pop(context, true); // Return true indicating upgrade success
        }
      });
    } catch (e) {
      setState(() {
        _isUpgrading = false;
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('PRO SELLER TIER'),
        backgroundColor: Colors.transparent,
        shape: Border.all(style: BorderStyle.none),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Hero Badge
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border, width: 2),
                  ),
                  child: const Text(
                    'RECOMMENDED FOR BULK SELLERS',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text(
                'TugTog Pro Seller',
                style: theme.textTheme.headlineLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Supercharge your inventory. Sell faster.',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // Features List
              Expanded(
                child: ListView(
                  children: const [
                    FeatureCard(
                      icon: Icons.document_scanner_outlined,
                      title: 'Unlimited Spine OCR Scans',
                      description: 'Take one photo of 10-15 stacked CD/Vinyl spines and list them all at once. No monthly limits.',
                    ),
                    FeatureCard(
                      icon: Icons.sync_alt_outlined,
                      title: 'Real-Time POS Integration',
                      description: 'Transform your tablet into an in-store checkout. Rings up items locally and automatically hides them online.',
                    ),
                    FeatureCard(
                      icon: Icons.insights_outlined,
                      title: 'Advanced Analytics',
                      description: 'Track price trends, identify high-demand pressings, and audit monthly sales payout sheets.',
                    ),
                  ],
                ),
              ),

              // Developer notice
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.muted.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border.withValues(alpha: 0.3), width: 1),
                ),
                child: const Text(
                  'DEV NOTICE: Clicking below invokes database RPC to bypass iOS sandbox IAP for immediate local testing.',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.foreground),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),

              // Success Banner
              if (_successMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.green.shade600,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border, width: 2),
                  ),
                  child: Text(
                    _successMessage!,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ),

              // Error Banner
              if (_errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border, width: 2),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ),

              // Purchase Button
              ElevatedButton(
                onPressed: _isUpgrading ? null : _upgradeToPro,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                ),
                child: _isUpgrading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'UNLOCK PRO SELLER • ₱149/mo',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Cancel and back to scan',
                    style: TextStyle(
                      color: AppColors.foreground,
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const FeatureCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border, width: 1.5),
              ),
              child: Icon(icon, color: AppColors.primary, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: AppColors.foreground,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
