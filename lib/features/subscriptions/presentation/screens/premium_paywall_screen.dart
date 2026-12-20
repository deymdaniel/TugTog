import 'dart:async';
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/core/services/revenuecat_service.dart';

class PremiumPaywallScreen extends StatefulWidget {
  const PremiumPaywallScreen({super.key});

  @override
  State<PremiumPaywallScreen> createState() => _PremiumPaywallScreenState();
}

class _PremiumPaywallScreenState extends State<PremiumPaywallScreen> {
  bool _isUpgrading = false;
  bool _isYearly = false;
  String? _errorMessage;
  String? _successMessage;

  int _currentFeatureIndex = 0;
  Timer? _featureTimer;

  final List<Map<String, dynamic>> _features = [
    {
      'icon': Icons.speed_outlined,
      'label': 'High-Velocity',
      'title': 'High-Velocity Bulk Listing',
      'desc':
          'Pre-configure condition, price, and notes before scanning to instantly build your inventory without typing.',
    },
    {
      'icon': Icons.checklist_rtl_outlined,
      'label': 'Batch Actions',
      'title': 'Batch Action Engine',
      'desc':
          'Multi-select dozens of scanned items at once to apply global price cuts or condition tags instantly.',
    },
    {
      'icon': Icons.edit_note_outlined,
      'label': 'Quick Edits',
      'title': 'Inline Quick Edits',
      'desc':
          'Tap directly on a queue item to instantly adjust price or condition without opening the full listing form.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _startFeatureTimer();
  }

  @override
  void dispose() {
    _featureTimer?.cancel();
    super.dispose();
  }

  void _startFeatureTimer() {
    _featureTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      setState(() {
        _currentFeatureIndex = (_currentFeatureIndex + 1) % _features.length;
      });
    });
  }

  Future<bool> _showDevBypassDialog(
    BuildContext context,
    String errorDetails,
  ) async {
    final supabase = Supabase.instance.client;
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1D24),
        title: const Text(
          'REVENUECAT CONFIGURATION ERROR',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'The RevenueCat SDK failed to fetch products from App Store Connect. This is normal during local development if product IDs or StoreKit profiles are not fully configured yet.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Original Error:',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.redAccent,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                errorDetails,
                style: const TextStyle(fontSize: 10, color: Colors.white54),
              ),
              const SizedBox(height: 16),
              const Text(
                'Would you like to bypass this and force-upgrade your account to PRO locally using the database dev RPC?',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  height: 1.4,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'CANCEL',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await supabase.rpc<void>(
                  'dev_upgrade_user_to_pro',
                  params: {'target_user_id': userId},
                );
                if (context.mounted) {
                  Navigator.pop(context, true);
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Dev upgrade failed: $e')),
                  );
                  Navigator.pop(context, false);
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
            ),
            child: const Text('BYPASS & UPGRADE'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _upgradeToPro() async {
    setState(() {
      _isUpgrading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final supabase = Supabase.instance.client;
      final userId = supabase.auth.currentUser?.id;

      if (userId == null) throw Exception('User not authenticated.');

      if (!RevenueCatService.instance.isInitialized) {
        if (kDebugMode) {
          await supabase.rpc<void>(
            'dev_upgrade_user_to_pro',
            params: {'target_user_id': userId},
          );
          setState(() {
            _successMessage =
                'Successfully upgraded to PRO via dev RPC! Restarting flow...';
          });
          await Future<void>.delayed(const Duration(seconds: 2));
          if (mounted) {
            Navigator.pop(context, true);
          }
          return;
        }
        throw Exception(
          'Dev bypass removed for security. Please manually change your role to "seller_pro" in the "profiles" table via Supabase Studio (http://127.0.0.1:54323) for local testing.',
        );
      }

      final success = await RevenueCatService.instance.purchaseProPackage(
        _isYearly,
      );
      if (!success) {
        throw Exception('Purchase cancelled or entitlement not activated.');
      }

      setState(() {
        _successMessage = 'Successfully upgraded to PRO! Restarting flow...';
      });

      // Provide a brief pause so they can see the success message
      await Future<void>.delayed(const Duration(seconds: 2));

      if (mounted) {
        Navigator.pop(context, true); // Return true to indicate success
      }
    } catch (e) {
      if (kDebugMode && mounted) {
        final bypassed = await _showDevBypassDialog(context, e.toString());
        if (bypassed && mounted) {
          setState(() {
            _successMessage = 'Successfully upgraded to PRO via dev RPC!';
          });
          await Future<void>.delayed(const Duration(seconds: 1));
          if (mounted) {
            Navigator.pop(context, true);
          }
          return;
        }
      }
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Upgrade failed: ${e.toString()}';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isUpgrading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Force dark mode for the paywall as per the design
    const backgroundColor = Color(0xFF0F1115); // Deep dark blue/black
    const surfaceColor = Color(0xFF1A1D24);
    final primaryColor = theme.colorScheme.primary;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Top Image Area
            Stack(
              children: [
                // Image Placeholder
                Container(
                  height: 450,
                  width: double.infinity,
                  color: surfaceColor,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _features[_currentFeatureIndex]['icon'] as IconData?,
                          size: 64,
                          color: primaryColor.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Add Image Here\n(${_features[_currentFeatureIndex]['label']})',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white54,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Gradient Overlay at bottom of image
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: 250,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, backgroundColor],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Content Area
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Title
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'TUGTOG',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white, width: 1.5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'PRO',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Dynamic Description
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Text(
                      _features[_currentFeatureIndex]['desc'] as String,
                      key: ValueKey<int>(_currentFeatureIndex),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // 3 Feature Icons Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(_features.length, (index) {
                      final isActive = index == _currentFeatureIndex;
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _currentFeatureIndex = index;
                            // Reset timer so it doesn't instantly switch
                            _featureTimer?.cancel();
                            _startFeatureTimer();
                          });
                        },
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 300),
                          opacity: isActive ? 1.0 : 0.4,
                          child: Column(
                            children: [
                              Icon(
                                _features[index]['icon'] as IconData?,
                                color: Colors.white,
                                size: 28,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _features[index]['label'] as String,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 40),

                  // Developer notice
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.1),
                        width: 1,
                      ),
                    ),
                    child: const Text(
                      'DEV NOTICE: Clicking below invokes database RPC to bypass iOS sandbox IAP for immediate testing.',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: Colors.white54,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),

                  // Plan Selection
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            if (!_isUpgrading) {
                              setState(() => _isYearly = false);
                            }
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              vertical: 16,
                              horizontal: 12,
                            ),
                            decoration: BoxDecoration(
                              color: !_isYearly
                                  ? primaryColor.withValues(alpha: 0.1)
                                  : surfaceColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: !_isYearly
                                    ? primaryColor
                                    : Colors.white.withValues(alpha: 0.2),
                                width: 2,
                              ),
                            ),
                            child: const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Monthly',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  '₱399',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Billed Monthly',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            if (!_isUpgrading) {
                              setState(() => _isYearly = true);
                            }
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              vertical: 16,
                              horizontal: 12,
                            ),
                            decoration: BoxDecoration(
                              color: _isYearly
                                  ? primaryColor.withValues(alpha: 0.1)
                                  : surfaceColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _isYearly
                                    ? primaryColor
                                    : Colors.white.withValues(alpha: 0.2),
                                width: 2,
                              ),
                            ),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Yearly',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      '₱3,790',
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text(
                                        'Save ₱998',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_isYearly)
                                  Positioned(
                                    top: -5,
                                    right: -5,
                                    child: Icon(
                                      Icons.star,
                                      color: Colors.yellow.shade600,
                                      size: 20,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Success / Error Banners
                  if (_successMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.green.shade600,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _successMessage!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),

                  if (_errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.error,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),

                  // Purchase Button
                  ElevatedButton(
                    onPressed: _isUpgrading ? null : _upgradeToPro,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: backgroundColor,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      minimumSize: const Size(double.infinity, 56),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    child: _isUpgrading
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              color: backgroundColor,
                              strokeWidth: 3,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Unlock Pro Seller',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward, size: 20),
                            ],
                          ),
                  ),
                  const SizedBox(height: 24),

                  // Bottom Links
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Terms of Use',
                        style: TextStyle(color: Colors.white54, fontSize: 10),
                      ),
                      SizedBox(width: 24),
                      Text(
                        'Restore',
                        style: TextStyle(color: Colors.white54, fontSize: 10),
                      ),
                      SizedBox(width: 24),
                      Text(
                        'Privacy Policy',
                        style: TextStyle(color: Colors.white54, fontSize: 10),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
