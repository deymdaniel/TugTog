import 'dart:async';
import 'package:flutter/foundation.dart' show kDebugMode;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/core/services/revenuecat_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/shared/widgets/progressive_fade.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';

class PremiumPaywallScreen extends StatefulWidget {
  const PremiumPaywallScreen({super.key});

  @override
  State<PremiumPaywallScreen> createState() => _PremiumPaywallScreenState();
}

class _PremiumPaywallScreenState extends State<PremiumPaywallScreen> {
  bool _isUpgrading = false;
  bool _isRestoring = false;
  bool _isYearly = false;
  String? _errorMessage;
  String? _successMessage;

  int _currentFeatureIndex = 0;
  Timer? _featureTimer;

  final List<Map<String, dynamic>> _features = [
    {
      'icon': Icons.qr_code_scanner_rounded,
      'label': 'Batch Scan',
      'badge': 'PRO WORKFLOW',
      'title': 'Batch Scanning',
      'desc':
          'Scan stacks of LP and CD barcodes continuously into a live studio queue without pausing between sleeves.',
      'preview': [
        {'title': 'Kind of Blue • Miles Davis', 'meta': 'LP • NM • ₱1,850'},
        {'title': 'Rumours • Fleetwood Mac', 'meta': 'LP • VG+ • ₱1,400'},
      ],
    },
    {
      'icon': Icons.edit_note_rounded,
      'label': 'Inline Edit',
      'badge': 'FAST TRIAGE',
      'title': 'Inline Queue Editing',
      'desc':
          'Tap any queued release to adjust price, Goldmine grade, or playback notes inline without opening a form.',
      'preview': [
        {'title': 'Tap price pill → ₱1,250', 'meta': 'Instant inline save'},
        {'title': 'Tap grade chip → VG+', 'meta': 'Zero modal hops'},
      ],
    },
    {
      'icon': Icons.tune_rounded,
      'label': 'Defaults',
      'badge': 'SMART PRESETS',
      'title': 'Pre-Scan Defaults',
      'desc':
          'Pre-configure condition grade, base price, and collector notes before scanning so every drop lands ready.',
      'preview': [
        {'title': 'Default Grade: NM', 'meta': 'Auto-applied to crate'},
        {'title': 'Default Price: ₱950', 'meta': 'Speeds up bulk intake'},
      ],
    },
    {
      'icon': Icons.layers_rounded,
      'label': 'Grouping',
      'badge': 'AUTO STACK',
      'title': 'Duplicate Grouping',
      'desc':
          'Automatically group identical pressings and catalog numbers to manage multi-copy crate inventory cleanly.',
      'preview': [
        {
          'title': '3× Thriller (1982 Pressing)',
          'meta': 'Grouped by catalog #',
        },
        {
          'title': '2× Dark Side of the Moon',
          'meta': 'Per-copy grading intact',
        },
      ],
    },
    {
      'icon': Icons.inventory_2_rounded,
      'label': 'Drafts',
      'badge': 'CLOUD DRAFTS',
      'title': 'Draft Batches',
      'desc':
          'Save in-progress scan crates as drafts and publish your entire batch to the marketplace when ready.',
      'preview': [
        {'title': 'Crate #04 • Jazz & Soul', 'meta': '18 drafts ready'},
        {'title': 'Crate #05 • 90s OPM CDs', 'meta': '12 drafts saved'},
      ],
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
      if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
      setState(() {
        _currentFeatureIndex = (_currentFeatureIndex + 1) % _features.length;
      });
    });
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
        throw Exception(
          'Subscriptions are temporarily unavailable. Please try again later.',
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

      await Future<void>.delayed(const Duration(seconds: 2));

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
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

  Future<void> _restorePurchases() async {
    if (_isUpgrading || _isRestoring) return;
    setState(() {
      _isRestoring = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      if (!RevenueCatService.instance.isInitialized) {
        setState(() {
          _errorMessage =
              'No active Pro subscription found in local preview mode.';
        });
        return;
      }

      await Purchases.restorePurchases();
      final isPro = await RevenueCatService.instance.checkAndSyncProStatus();
      if (!mounted) return;
      if (isPro) {
        setState(() {
          _successMessage = 'Pro subscription restored!';
        });
        await Future<void>.delayed(const Duration(seconds: 1));
        if (mounted) {
          Navigator.pop(context, true);
        }
      } else {
        setState(() {
          _errorMessage =
              'No active Pro subscription was found for this account.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Restore failed: ${e.toString()}';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRestoring = false;
        });
      }
    }
  }

  void _showLegalModal({required String title, required String body}) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1A1D24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        content: Text(
          body,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            child: const Text(
              'OK',
              style: TextStyle(
                color: AppColors.darkAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureShowcaseCard(
    Map<String, dynamic> feature,
    Color primaryColor,
    Color surfaceColor,
    bool disableAnimations,
  ) {
    final previewItems = (feature['preview'] as List<dynamic>)
        .cast<Map<String, String>>();
    final icon = feature['icon'] as IconData;
    final badge = feature['badge'] as String;
    final title = feature['title'] as String;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            primaryColor.withValues(alpha: 0.24),
            surfaceColor,
            const Color(0xFF13161E),
          ],
        ),
        border: Border.all(
          color: AppColors.darkAccent.withValues(alpha: 0.28),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.16),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: AnimatedSwitcher(
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 280),
        child: Column(
          key: ValueKey<String>(title),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [primaryColor, AppColors.accent],
                    ),
                    border: Border.all(color: Colors.white24, width: 1.5),
                  ),
                  child: Icon(icon, size: 26, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.darkAccent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badge,
                          style: const TextStyle(
                            color: AppColors.darkAccent,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...previewItems.map((item) {
              return Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 0.5,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.album_rounded,
                      size: 18,
                      color: AppColors.darkAccent.withValues(alpha: 0.9),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['title']!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item['meta']!,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: AppColors.darkAccent,
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    const backgroundColor = Color(0xFF0F1115);
    const surfaceColor = Color(0xFF1A1D24);
    final primaryColor = theme.colorScheme.primary;
    final topSafePadding = MediaQuery.paddingOf(context).top;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: ProgressiveFade(
        child: SingleChildScrollView(
          child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                // Studio Feature Showcase
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        primaryColor.withValues(alpha: 0.14),
                        backgroundColor,
                      ],
                    ),
                  ),
                  padding: EdgeInsets.fromLTRB(24, topSafePadding + 56, 24, 24),
                  child: _buildFeatureShowcaseCard(
                    _features[_currentFeatureIndex],
                    primaryColor,
                    surfaceColor,
                    disableAnimations,
                  ),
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
                              border: Border.all(
                                color: Colors.white,
                                width: 1.5,
                              ),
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
                        duration: disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 300),
                        child: Text(
                          _features[_currentFeatureIndex]['desc'] as String? ??
                              '',
                          key: ValueKey<int>(_currentFeatureIndex),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Feature Selector Row
                      Row(
                        children: List.generate(_features.length, (index) {
                          final isActive = index == _currentFeatureIndex;
                          final item = _features[index];
                          return Expanded(
                            child: Semantics(
                              button: true,
                              selected: isActive,
                              label: item['title'] as String,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  setState(() {
                                    _currentFeatureIndex = index;
                                    _featureTimer?.cancel();
                                    _startFeatureTimer();
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 2,
                                  ),
                                  child: AnimatedOpacity(
                                    duration: disableAnimations
                                        ? Duration.zero
                                        : const Duration(milliseconds: 250),
                                    opacity: isActive ? 1.0 : 0.45,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          item['icon'] as IconData,
                                          color: isActive
                                              ? AppColors.darkAccent
                                              : Colors.white,
                                          size: 24,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          item['label'] as String,
                                          textAlign: TextAlign.center,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: isActive
                                                ? Colors.white
                                                : Colors.white70,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 28),

                      // Developer notice (debug builds only)
                      if (kDebugMode)
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.1),
                              width: 1,
                            ),
                          ),
                          child: const Text(
                            'DEV NOTICE: Sandbox Bypass Active — clicking below invokes database dev RPC when StoreKit is unconfigured.',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.white60,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),

                      // Plan Selection
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: !_isYearly,
                              label: 'Monthly plan, 399 pesos billed monthly',
                              child: GestureDetector(
                                onTap: () {
                                  if (!_isUpgrading) {
                                    setState(() => _isYearly = false);
                                  }
                                },
                                child: AnimatedContainer(
                                  duration: disableAnimations
                                      ? Duration.zero
                                      : const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: !_isYearly
                                        ? primaryColor.withValues(alpha: 0.12)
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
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
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: _isYearly,
                              label: 'Yearly plan, 3790 pesos, save 998 pesos',
                              child: GestureDetector(
                                onTap: () {
                                  if (!_isUpgrading) {
                                    setState(() => _isYearly = true);
                                  }
                                },
                                child: AnimatedContainer(
                                  duration: disableAnimations
                                      ? Duration.zero
                                      : const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _isYearly
                                        ? primaryColor.withValues(alpha: 0.12)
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
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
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
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(
                                                alpha: 0.15,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: const Text(
                                              'Save ₱998',
                                              style: TextStyle(
                                                fontSize: 11,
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
                        onPressed: _isUpgrading || _isRestoring
                            ? null
                            : _upgradeToPro,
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
                      const SizedBox(height: 16),

                      // Bottom Links
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        children: [
                          TextButton(
                            onPressed: () => _showLegalModal(
                              title: 'Terms of Use',
                              body:
                                  'TugTog Pro is billed monthly or annually via your Apple ID or Google Play account. Subscriptions automatically renew unless canceled at least 24 hours before the end of the current billing period. You can manage or cancel anytime in your store account settings.',
                            ),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(44, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              foregroundColor: Colors.white70,
                            ),
                            child: const Text(
                              'Terms of Use',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _isRestoring ? null : _restorePurchases,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(44, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              foregroundColor: Colors.white70,
                            ),
                            child: _isRestoring
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      color: Colors.white70,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'Restore',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                          TextButton(
                            onPressed: () => _showLegalModal(
                              title: 'Privacy Policy',
                              body:
                                  'TugTog stores only the account, listing, and order metadata needed to operate marketplace escrow and Pro seller tools. Subscription receipts are verified securely through RevenueCat without selling personal data to third parties.',
                            ),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(44, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              foregroundColor: Colors.white70,
                            ),
                            child: const Text(
                              'Privacy Policy',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: BottomPadding.of(context, minimum: 32)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}
