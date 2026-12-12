import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/netzone_theme.dart';
import '../utils/image_utils.dart';

class IntroSplash extends StatefulWidget {
  final String? logoWhiteUrl;
  final VoidCallback onFinished;

  const IntroSplash({
    super.key,
    this.logoWhiteUrl,
    required this.onFinished,
  });

  @override
  State<IntroSplash> createState() => _IntroSplashState();
}

class _IntroSplashState extends State<IntroSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enterController;
  late final Animation<double> _fadeIn;
  late final Animation<double> _scaleIn;
  bool _fadingOut = false;
  Timer? _holdTimer;
  Timer? _doneTimer;

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _fadeIn = CurvedAnimation(
      parent: _enterController,
      curve: Curves.easeOut,
    );
    _scaleIn = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _enterController, curve: Curves.easeOutCubic),
    );
    _enterController.forward();

    _holdTimer = Timer(const Duration(milliseconds: 1550), () {
      if (!mounted) return;
      setState(() => _fadingOut = true);
      _doneTimer = Timer(const Duration(milliseconds: 280), () {
        if (mounted) widget.onFinished();
      });
    });
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _doneTimer?.cancel();
    _enterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _fadingOut ? 0.0 : 1.0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              NetzoneColors.navyPrimary,
              NetzoneColors.navyDeep,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: FadeTransition(
              opacity: _fadeIn,
              child: ScaleTransition(
                scale: _scaleIn,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: buildBrandImageWidget(
                          widget.logoWhiteUrl,
                          fallbackAsset: defaultWhiteLogoAssetPath,
                          height: 76,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Netzone Business Manager',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Billing & Invoice Management',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: NetzoneColors.textMutedDark,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
