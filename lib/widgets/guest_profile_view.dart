import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/widgets/bouncing_button.dart';
import 'package:tugtog/widgets/auth_bottom_sheet.dart';

class GuestProfileView extends StatefulWidget {
  const GuestProfileView({super.key});

  @override
  State<GuestProfileView> createState() => _GuestProfileViewState();
}

class _GuestProfileViewState extends State<GuestProfileView>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  int _sequenceIndex = 0;

  late Animation<double> _barcodeOpacity;
  late Animation<double> _laserPosition;
  late Animation<double> _laserOpacity;
  late Animation<double> _albumScale;
  late Animation<double> _albumOpacity;

  final List<String> _albumBases = [
    'assets/images/mockups/album1',
    'assets/images/mockups/album2',
    'assets/images/mockups/album3',
    'assets/images/mockups/album4',
    'assets/images/mockups/album5',
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );

    _barcodeOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 30,
      ), // 0.0 -> 0.30
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.0,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 10,
      ), // 0.30 -> 0.40
      TweenSequenceItem(
        tween: ConstantTween<double>(0.0),
        weight: 45,
      ), // 0.40 -> 0.85
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 15,
      ), // 0.85 -> 1.00
    ]).animate(_controller);

    _laserPosition = Tween<double>(begin: 95.0, end: 180.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.30, curve: Curves.easeInOutSine),
      ),
    );

    _laserOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 30,
      ), // 0.0 -> 0.30
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0),
        weight: 5,
      ), // 0.30 -> 0.35
      TweenSequenceItem(
        tween: ConstantTween<double>(0.0),
        weight: 65,
      ), // 0.35 -> 1.00
    ]).animate(_controller);

    _albumScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: ConstantTween<double>(0.0),
        weight: 40,
      ), // 0.0 -> 0.40
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 15,
      ), // 0.40 -> 0.55
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 30,
      ), // 0.55 -> 0.85
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.0,
          end: 0.9,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 15,
      ), // 0.85 -> 1.00
    ]).animate(_controller);

    _albumOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: ConstantTween<double>(0.0),
        weight: 40,
      ), // 0.0 -> 0.40
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0),
        weight: 10,
      ), // 0.40 -> 0.50
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 35,
      ), // 0.50 -> 0.85
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0),
        weight: 15,
      ), // 0.85 -> 1.00
    ]).animate(_controller);

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (mounted) {
          setState(() {
            _sequenceIndex = (_sequenceIndex + 1) % _albumBases.length;
          });
        }
        _controller.forward(from: 0.0);
      }
    });

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final dpr = MediaQuery.of(context).devicePixelRatio;
    final String breakpoint = dpr <= 2.0 ? '-300' : '-600';
    final String currentAlbumAsset =
        '${_albumBases[_sequenceIndex]}$breakpoint.webp';

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'PROFILE',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.5),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Pure Flutter Animated Barcode Scanner Showcase
              Center(
                child: SizedBox(
                  width: 280,
                  height: 280,
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          // Custom Barcode SVG replica
                          Opacity(
                            opacity: _barcodeOpacity.value,
                            child: SvgPicture.asset(
                              'Barcode.svg',
                              width: 280,
                              height: 280,
                              colorFilter: ColorFilter.mode(
                                isDark ? Colors.white24 : Colors.black26,
                                BlendMode.srcIn,
                              ),
                            ),
                          ),

                          // Animated Scanning Red Line
                          Positioned(
                            top: _laserPosition.value,
                            left: 50,
                            right: 50,
                            child: Opacity(
                              opacity: _laserOpacity.value,
                              child: Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Colors.redAccent,
                                  borderRadius: BorderRadius.circular(2),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.redAccent.withValues(
                                        alpha: 0.6,
                                      ),
                                      blurRadius: 12,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Album Art Popup
                          if (_albumOpacity.value > 0.0)
                            Positioned.fill(
                              child: Center(
                                child: Opacity(
                                  opacity: _albumOpacity.value,
                                  child: Transform.scale(
                                    scale: _albumScale.value,
                                    child: Container(
                                      width: 220,
                                      height: 220,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(16),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: isDark ? 0.4 : 0.15,
                                            ),
                                            blurRadius: 16,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      child: Stack(
                                        children: [
                                          Positioned.fill(
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              child: Image.asset(
                                                currentAlbumAsset,
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                          ),
                                          Positioned.fill(
                                            child: Container(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                                border: Border.all(
                                                  color: isDark
                                                      ? Colors.white12
                                                      : Colors.black12,
                                                  width: 1.0,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'Unlock the full TugTog experience',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  height: 1.2,
                  letterSpacing: -0.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Create an account to track orders, save your favorite listings, and start selling your media with our rapid barcode scanner.',
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.white60 : Colors.black54,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              BouncingButton(
                onPressed: () {
                  AuthBottomSheet.show(context, isSignUp: true);
                },
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: const Text(
                  'JOIN TUGTOG',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Already have an account? ',
                    style: TextStyle(
                      color: isDark ? Colors.white60 : Colors.black54,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      AuthBottomSheet.show(context, isSignUp: false);
                    },
                    child: Text(
                      'Sign In',
                      style: TextStyle(
                        color: isDark
                            ? AppColors.darkPrimary
                            : AppColors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
