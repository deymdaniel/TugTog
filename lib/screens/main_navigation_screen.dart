import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/theme/app_theme.dart';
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

  final List<Widget> _screens = const [
    MarketplaceFeedScreen(),
    ExploreScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          // Instant IndexedStack preserves state of tabs
          IndexedStack(index: _currentIndex, children: _screens),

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
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _buildNavItem(0, LucideIcons.home, 'Home', isDark),
                            _buildNavItem(
                              1,
                              LucideIcons.compass,
                              'Explore',
                              isDark,
                            ),
                            _buildNavItem(
                              2,
                              LucideIcons.user,
                              'Profile',
                              isDark,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Colored Circle (List)
                GestureDetector(
                  onTapDown: (_) => setState(() => _isAddButtonPressed = true),
                  onTapUp: (_) => setState(() => _isAddButtonPressed = false),
                  onTapCancel: () => setState(() => _isAddButtonPressed = false),
                  onTap: () {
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
                  },
                  child: AnimatedScale(
                    scale: _isAddButtonPressed ? 0.85 : 1.0,
                    duration: const Duration(milliseconds: 150),
                    curve: Curves.easeOutBack,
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
                            size: 26,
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
      child: GestureDetector(
        onTap: () => setState(() => _currentIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark
                      ? AppColors.darkPrimary.withOpacity(0.2)
                      : AppColors.primary.withOpacity(0.12))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(
              34,
            ), // Concentric to the outer 40 radius minus padding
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
