import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/shared/widgets/auth_bottom_sheet.dart';
import 'package:tugtog/features/marketplace/presentation/screens/marketplace_feed_screen.dart';
import 'package:tugtog/features/explore/presentation/screens/explore_screen.dart';
import 'package:tugtog/features/chat/presentation/screens/chat_inbox_screen.dart';
import 'package:tugtog/features/scanner/presentation/screens/scan_listing_screen.dart';
import 'package:tugtog/features/profile/presentation/screens/profile_screen.dart';
import 'package:tugtog/core/utils/device_performance.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;
  bool _isAddButtonPressed = false;
  int? _pressedIndex;
  late final List<Widget> _screens;

  RealtimeChannel? _chatChannel;
  bool _hasUnreadMessages = false;
  StreamSubscription<AuthState>? _authStateSubscription;

  @override
  void initState() {
    super.initState();
    _screens = [
      const MarketplaceFeedScreen(),
      const ExploreScreen(),
      const ChatInboxScreen(),
      const ProfileScreen(),
    ];

    _authStateSubscription = SupabaseService
        .instance
        .client
        .auth
        .onAuthStateChange
        .listen((data) {
          if (mounted) {
            if (data.session != null) {
              _checkUnreadMessages();
              _subscribeToChatUpdates();
            } else {
              _chatChannel?.unsubscribe();
              _chatChannel = null;
              setState(() {
                _hasUnreadMessages = false;
              });
            }
          }
        });

    _checkUnreadMessages();
    _subscribeToChatUpdates();
  }

  @override
  void dispose() {
    _authStateSubscription?.cancel();
    _chatChannel?.unsubscribe();
    super.dispose();
  }

  Future<void> _checkUnreadMessages() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) return;

    try {
      final response = await SupabaseService.instance.client
          .from('chat_rooms')
          .select(
            'unread_buyer_count, unread_seller_count, buyer_id, seller_id',
          )
          .or('buyer_id.eq.${user.id},seller_id.eq.${user.id}');

      bool hasUnread = false;
      for (var room in response) {
        if (room['buyer_id'] == user.id &&
            ((room['unread_buyer_count'] as int?) ?? 0) > 0) {
          hasUnread = true;
          break;
        }
        if (room['seller_id'] == user.id &&
            ((room['unread_seller_count'] as int?) ?? 0) > 0) {
          hasUnread = true;
          break;
        }
      }

      if (mounted) {
        setState(() {
          _hasUnreadMessages = hasUnread;
        });
      }
    } catch (e) {
      // Ignore
    }
  }

  void _subscribeToChatUpdates() {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) return;

    _chatChannel?.unsubscribe();

    _chatChannel = SupabaseService.instance.client
        .channel('public:chat_rooms_nav')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'chat_rooms',
          callback: (payload) {
            _checkUnreadMessages();
          },
        )
        .subscribe();
  }

  void _handleSlide(Offset localPosition, double width) {
    final segmentWidth = width / 4;
    int newIndex = (localPosition.dx / segmentWidth).floor().clamp(0, 3);

    if (_currentIndex == newIndex) {
      SupabaseService.instance.notifyNavigationTabTapped(newIndex);
    }

    if (_pressedIndex != newIndex) {
      if (_pressedIndex != null) HapticFeedback.selectionClick();
      setState(() {
        _pressedIndex = newIndex;
        _currentIndex = newIndex;
      });

      // If we enter the inbox, immediately optimistically clear the badge
      if (newIndex == 2) {
        setState(() {
          _hasUnreadMessages = false;
        });
      } else {
        _checkUnreadMessages();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final useOpaqueSurface =
        DevicePerformance.isLowPerformanceDevice || highContrast;
    final bottomPadding = math.max(
      20.0,
      MediaQuery.paddingOf(context).bottom + 8.0,
    );

    return Scaffold(
      body: Stack(
        children: [
          // IndexedStack maintains state of tabs and displays the active one instantly
          IndexedStack(index: _currentIndex, children: _screens),

          // Floating Frosted Glass Bottom Navigation Bar & List Button
          Positioned(
            left: 20,
            right: 20,
            bottom: bottomPadding,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Row(
                  children: [
                    // Translucent Pill (Home, Explore, Inbox, Profile)
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(40),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(
                            sigmaX: useOpaqueSurface ? 0.0 : 30.0,
                            sigmaY: useOpaqueSurface ? 0.0 : 30.0,
                          ),
                          child: Container(
                            height: 72,
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: highContrast
                                  ? (isDark
                                        ? AppColors.darkSurface
                                        : Colors.white)
                                  : DevicePerformance.isLowPerformanceDevice
                                  ? (isDark
                                        ? Colors.black.withValues(alpha: 0.95)
                                        : Colors.white.withValues(alpha: 0.95))
                                  : (isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.black.withValues(alpha: 0.03)),
                              borderRadius: BorderRadius.circular(40),
                              border: Border.all(
                                color: highContrast
                                    ? (isDark ? Colors.white38 : Colors.black26)
                                    : (isDark
                                          ? Colors.white.withValues(alpha: 0.1)
                                          : Colors.black.withValues(
                                              alpha: 0.05,
                                            )),
                                width: 1,
                              ),
                            ),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final itemWidth = constraints.maxWidth / 4;
                                final activeBgColor = isDark
                                    ? AppColors.darkPrimary.withValues(
                                        alpha: 0.2,
                                      )
                                    : AppColors.primary.withValues(alpha: 0.12);

                                return GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onPanDown: (details) {
                                    HapticFeedback.lightImpact();
                                    _handleSlide(
                                      details.localPosition,
                                      constraints.maxWidth,
                                    );
                                  },
                                  onPanUpdate: (details) => _handleSlide(
                                    details.localPosition,
                                    constraints.maxWidth,
                                  ),
                                  onPanEnd: (_) =>
                                      setState(() => _pressedIndex = null),
                                  onPanCancel: () =>
                                      setState(() => _pressedIndex = null),
                                  child: Stack(
                                    children: [
                                      // Sliding highlight background indicator
                                      AnimatedPositioned(
                                        duration: disableAnimations
                                            ? Duration.zero
                                            : const Duration(milliseconds: 300),
                                        curve: Curves.easeOutCubic,
                                        left: _currentIndex * itemWidth,
                                        top: 0,
                                        bottom: 0,
                                        width: itemWidth,
                                        child: AnimatedScale(
                                          scale: disableAnimations
                                              ? 1.0
                                              : (_pressedIndex != null
                                                    ? 0.90
                                                    : 1.0),
                                          duration: disableAnimations
                                              ? Duration.zero
                                              : const Duration(
                                                  milliseconds: 200,
                                                ),
                                          curve: Curves.easeOutBack,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: activeBgColor,
                                              borderRadius:
                                                  BorderRadius.circular(34),
                                            ),
                                          ),
                                        ),
                                      ),
                                      // Nav items row on top
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceEvenly,
                                        children: [
                                          _buildNavItem(
                                            0,
                                            LucideIcons.home,
                                            'Home',
                                            isDark,
                                            disableAnimations:
                                                disableAnimations,
                                          ),
                                          _buildNavItem(
                                            1,
                                            LucideIcons.compass,
                                            'Explore',
                                            isDark,
                                            disableAnimations:
                                                disableAnimations,
                                          ),
                                          _buildNavItem(
                                            2,
                                            LucideIcons.messageCircle,
                                            'Inbox',
                                            isDark,
                                            hasBadge: _hasUnreadMessages,
                                            disableAnimations:
                                                disableAnimations,
                                          ),
                                          _buildNavItem(
                                            3,
                                            LucideIcons.user,
                                            'Profile',
                                            isDark,
                                            disableAnimations:
                                                disableAnimations,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Colored Circle (List)
                    Tooltip(
                      message: 'Sell or scan item',
                      excludeFromSemantics: true,
                      child: Semantics(
                        button: true,
                        label: 'Sell or scan item',
                        child: GestureDetector(
                          onTapDown: (_) {
                            HapticFeedback.lightImpact();
                            setState(() => _isAddButtonPressed = true);
                          },
                          onTapUp: (_) {
                            HapticFeedback.mediumImpact();
                            setState(() => _isAddButtonPressed = false);
                          },
                          onTapCancel: () =>
                              setState(() => _isAddButtonPressed = false),
                          onTap: () {
                            final user = SupabaseService
                                .instance
                                .client
                                .auth
                                .currentUser;
                            void navigateToScan() {
                              Navigator.push(
                                context,
                                PageRouteBuilder<void>(
                                  pageBuilder:
                                      (
                                        context,
                                        animation,
                                        secondaryAnimation,
                                      ) => const ScanListingScreen(),
                                  transitionsBuilder:
                                      (
                                        context,
                                        animation,
                                        secondaryAnimation,
                                        child,
                                      ) {
                                        const begin = Offset(
                                          0.0,
                                          1.0,
                                        ); // Slide up from bottom
                                        const end = Offset.zero;
                                        const curve = Curves.easeOutCubic;
                                        final tween = Tween(
                                          begin: begin,
                                          end: end,
                                        ).chain(CurveTween(curve: curve));
                                        return SlideTransition(
                                          position: animation.drive(tween),
                                          child: child,
                                        );
                                      },
                                  transitionDuration: disableAnimations
                                      ? Duration.zero
                                      : const Duration(milliseconds: 300),
                                ),
                              );
                            }

                            if (user == null) {
                              AuthBottomSheet.show(
                                context,
                                isSignUp: true,
                                onSuccess: navigateToScan,
                              );
                            } else {
                              navigateToScan();
                            }
                          },
                          child: AnimatedScale(
                            scale: disableAnimations
                                ? 1.0
                                : (_isAddButtonPressed ? 0.88 : 1.0),
                            duration: disableAnimations
                                ? Duration.zero
                                : const Duration(milliseconds: 200),
                            curve: Curves.easeOutBack,
                            child: AnimatedContainer(
                              duration: disableAnimations
                                  ? Duration.zero
                                  : const Duration(milliseconds: 200),
                              curve: Curves.easeOutCubic,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        (isDark
                                                ? AppColors.darkPrimary
                                                : AppColors.primary)
                                            .withValues(
                                              alpha: _isAddButtonPressed
                                                  ? 0.1
                                                  : 0.3,
                                            ),
                                    blurRadius: _isAddButtonPressed ? 8 : 16,
                                    spreadRadius: _isAddButtonPressed ? 0 : 2,
                                    offset: _isAddButtonPressed
                                        ? const Offset(0, 4)
                                        : const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(36),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(
                                    sigmaX: useOpaqueSurface ? 0.0 : 30.0,
                                    sigmaY: useOpaqueSurface ? 0.0 : 30.0,
                                  ),
                                  child: Container(
                                    height: 72,
                                    width: 72,
                                    decoration: BoxDecoration(
                                      color: useOpaqueSurface
                                          ? (isDark
                                                ? AppColors.darkSurface
                                                : Colors.white)
                                          : (isDark
                                                ? AppColors.darkPrimary
                                                      .withValues(alpha: 0.25)
                                                : AppColors.primary.withValues(
                                                    alpha: 0.15,
                                                  )),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: useOpaqueSurface
                                            ? (isDark
                                                  ? (highContrast
                                                        ? Colors.white54
                                                        : Colors.white24)
                                                  : (highContrast
                                                        ? Colors.black38
                                                        : Colors.black12))
                                            : (isDark
                                                  ? AppColors.darkPrimary
                                                        .withValues(alpha: 0.5)
                                                  : AppColors.primary
                                                        .withValues(
                                                          alpha: 0.3,
                                                        )),
                                        width: 1,
                                      ),
                                    ),
                                    child: Icon(
                                      LucideIcons.plus,
                                      color: isDark
                                          ? AppColors.darkPrimary
                                          : AppColors.primary,
                                      size: 28,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(
    int index,
    IconData icon,
    String label,
    bool isDark, {
    bool hasBadge = false,
    bool disableAnimations = false,
  }) {
    final isSelected = _currentIndex == index;
    final activeColor = isDark ? AppColors.darkPrimary : AppColors.primary;
    final inactiveColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: label,
        excludeSemantics: true,
        child: AnimatedScale(
          scale: disableAnimations
              ? 1.0
              : (_pressedIndex == index ? 0.90 : 1.0),
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 200),
          curve: Curves.easeOutBack,
          child: Container(
            decoration: const BoxDecoration(color: Colors.transparent),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    begin: isSelected ? 1.0 : 0.0,
                    end: isSelected ? 1.0 : 0.0,
                  ),
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) {
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          icon,
                          color: Color.lerp(inactiveColor, activeColor, value),
                          size: 22.0 + (value * 2.0),
                        ),
                        if (hasBadge)
                          Positioned(
                            top: -2,
                            right: -4,
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: Colors.redAccent,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 2),
                AnimatedDefaultTextStyle(
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? activeColor : inactiveColor,
                  ),
                  child: Text(label),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
