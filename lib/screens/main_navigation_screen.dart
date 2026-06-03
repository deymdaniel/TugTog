import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/widgets/auth_bottom_sheet.dart';
import 'marketplace_feed_screen.dart';
import 'explore_screen.dart';
import 'scan_listing_screen.dart';
import 'profile_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;
  bool _isAddButtonPressed = false;
  int? _pressedIndex;
  late PageController _pageController;
  final GlobalKey<ExploreScreenState> _exploreKey = GlobalKey<ExploreScreenState>();
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
    _screens = [
      const MarketplaceFeedScreen(),
      ExploreScreen(key: _exploreKey),
      const ProfileScreen(),
    ];
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _handleSlide(Offset localPosition, double width) {
    final segmentWidth = width / 3;
    int newIndex = (localPosition.dx / segmentWidth).floor().clamp(0, 2);

    if (_currentIndex == newIndex && newIndex == 1) {
      _exploreKey.currentState?.resetFilters();
    }

    if (_pressedIndex != newIndex) {
      if (_pressedIndex != null) HapticFeedback.selectionClick();
      setState(() {
        _pressedIndex = newIndex;
        _currentIndex = newIndex;
      });
      _pageController.animateToPage(
        newIndex,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          // PageView handles the sliding transitions between tabs
          PageView(
            controller: _pageController,
            onPageChanged: (index) {
              if (_currentIndex != index) {
                HapticFeedback.selectionClick();
                setState(() {
                  _currentIndex = index;
                });
              }
            },
            children: _screens,
          ),

          // Floating Frosted Glass Bottom Navigation Bar & List Button
          Positioned(
            left: 20,
            right: 20,
            bottom: 20, // <-- EDIT THIS to move nav up or down
            child: Row(
              children: [
                // Translucent Pill (Home, Explore, Profile)
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(40),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                      child: Container(
                        height: 72,
                        padding: const EdgeInsets.all(
                          6,
                        ), // <-- EDIT THIS to change inner pill padding
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withOpacity(0.08)
                              : Colors.black.withOpacity(0.03),
                          borderRadius: BorderRadius.circular(40),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withOpacity(0.1)
                                : Colors.black.withOpacity(0.05),
                            width: 1,
                          ),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final itemWidth = constraints.maxWidth / 3;
                            final activeBgColor = isDark
                                ? AppColors.darkPrimary.withOpacity(0.2)
                                : AppColors.primary.withOpacity(0.12);

                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanDown: (details) {
                                HapticFeedback.lightImpact();
                                _handleSlide(details.localPosition, constraints.maxWidth);
                              },
                              onPanUpdate: (details) => _handleSlide(details.localPosition, constraints.maxWidth),
                              onPanEnd: (_) => setState(() => _pressedIndex = null),
                              onPanCancel: () => setState(() => _pressedIndex = null),
                              child: Stack(
                                children: [
                                  // Sliding highlight background indicator
                                  AnimatedPositioned(
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeOutCubic,
                                    left: _currentIndex * itemWidth,
                                    top: 0,
                                    bottom: 0,
                                    width: itemWidth,
                                    child: AnimatedScale(
                                      scale: _pressedIndex != null ? 0.90 : 1.0,
                                      duration: const Duration(milliseconds: 200),
                                      curve: Curves.easeOutBack,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: activeBgColor,
                                          borderRadius: BorderRadius.circular(34),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Nav items row on top
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                    children: [
                                      _buildNavItem(0, LucideIcons.home, 'Home', isDark),
                                      _buildNavItem(1, LucideIcons.compass, 'Explore', isDark),
                                      _buildNavItem(2, LucideIcons.user, 'Profile', isDark),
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
                GestureDetector(
                  onTapDown: (_) {
                    HapticFeedback.lightImpact();
                    setState(() => _isAddButtonPressed = true);
                  },
                  onTapUp: (_) {
                    HapticFeedback.mediumImpact();
                    setState(() => _isAddButtonPressed = false);
                  },
                  onTapCancel: () => setState(() => _isAddButtonPressed = false),
                  onTap: () {
                    final user = SupabaseService.instance.client.auth.currentUser;
                    void navigateToScan() {
                      Navigator.push(
                        context,
                        PageRouteBuilder(
                          pageBuilder: (context, animation, secondaryAnimation) => const ScanListingScreen(),
                          transitionsBuilder: (context, animation, secondaryAnimation, child) {
                            const begin = Offset(0.0, 1.0); // Slide up from bottom
                            const end = Offset.zero;
                            const curve = Curves.easeOutCubic;
                            final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
                            return SlideTransition(
                              position: animation.drive(tween),
                              child: child,
                            );
                          },
                          transitionDuration: const Duration(milliseconds: 300),
                        ),
                      );
                    }

                    if (user == null) {
                      AuthBottomSheet.show(context, onSuccess: navigateToScan);
                    } else {
                      navigateToScan();
                    }
                  },
                  child: AnimatedScale(
                    scale: _isAddButtonPressed ? 0.88 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutBack,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: (isDark ? AppColors.darkPrimary : AppColors.primary).withOpacity(_isAddButtonPressed ? 0.1 : 0.3),
                            blurRadius: _isAddButtonPressed ? 8 : 16,
                            spreadRadius: _isAddButtonPressed ? 0 : 2,
                            offset: _isAddButtonPressed ? const Offset(0, 4) : const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(36),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                          child: Container(
                            height: 72,
                            width: 72,
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.darkPrimary.withOpacity(0.25) : AppColors.primary.withOpacity(0.15),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isDark ? AppColors.darkPrimary.withOpacity(0.5) : AppColors.primary.withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              LucideIcons.plus,
                              color: isDark ? AppColors.darkPrimary : AppColors.primary,
                              size: 28,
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
        ],
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label, bool isDark) {
    final isSelected = _currentIndex == index;
    final activeColor = isDark ? AppColors.darkPrimary : AppColors.primary;
    final inactiveColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Expanded(
      child: AnimatedScale(
        scale: _pressedIndex == index ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.transparent,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: isSelected ? 1.0 : 0.0,
                  end: isSelected ? 1.0 : 0.0,
                ),
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                builder: (context, value, child) {
                  return Icon(
                    icon,
                    color: Color.lerp(inactiveColor, activeColor, value),
                    size: 22.0 + (value * 2.0),
                  );
                },
              ),
              const SizedBox(height: 2),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? activeColor : inactiveColor,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
