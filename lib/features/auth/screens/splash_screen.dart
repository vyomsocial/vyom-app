import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/adult_eligibility.dart';
import '../widgets/cosmic_splash/galaxy_painter.dart';
import '../widgets/cosmic_splash/light_universe_painter.dart';

const _splashBackground = Color(0xFFFFFFFF);
const _brandBlue = Color(0xFF326DBB);

/// Branded splash screen shown while the existing session/profile route is
/// restored. It deliberately leaves authentication and route ownership in the
/// existing services and named-route architecture.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _entranceController;
  late final AnimationController _universeController;
  late final Animation<double> _galaxyOpacity;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;
  late final Animation<double> _taglineOpacity;

  Timer? _navigationTimer;
  Future<bool>? _profileCompleteFuture;
  Future<bool>? _adultEligibilityFuture;
  bool _motionPreferenceInitialized = false;
  bool _reduceMotion = false;
  bool _profileCheckPending = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: _splashBackground,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _universeController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
    _galaxyOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0, 0.72, curve: Curves.easeOut),
    );
    _logoOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.12, 0.72, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.92, end: 1).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.08, 0.82, curve: Curves.easeOutCubic),
      ),
    );
    _taglineOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.48, 1, curve: Curves.easeOut),
    );

    if (AuthService.instance.isAuthenticated) {
      _profileCheckPending = true;
      _profileCompleteFuture = DatabaseService.instance.isProfileComplete();
      _adultEligibilityFuture = _loadAdultEligibility();
      _profileCompleteFuture!.then(
        (_) => _finishProfileCheck(),
        onError: (Object _) => _finishProfileCheck(),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shouldReduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!_motionPreferenceInitialized || _reduceMotion != shouldReduceMotion) {
      _motionPreferenceInitialized = true;
      _reduceMotion = shouldReduceMotion;
      if (shouldReduceMotion) {
        _entranceController.value = 1;
        _universeController.stop();
      } else if (!_entranceController.isAnimating &&
          !_entranceController.isCompleted) {
        _entranceController.forward();
      }
      if (!shouldReduceMotion && !_universeController.isAnimating) {
        _universeController.repeat();
      }
      _scheduleNavigation(shouldReduceMotion);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_reduceMotion || _navigated) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _entranceController.stop();
      _universeController.stop();
    } else if (state == AppLifecycleState.resumed) {
      if (!_entranceController.isCompleted) _entranceController.forward();
      if (!_reduceMotion) _universeController.repeat();
    }
  }

  void _finishProfileCheck() {
    if (!mounted || !_profileCheckPending) return;
    setState(() => _profileCheckPending = false);
  }

  void _scheduleNavigation(bool reduceMotion) {
    _navigationTimer?.cancel();
    _navigationTimer = Timer(
      Duration(milliseconds: reduceMotion ? 16 : 1800),
      _navigateNext,
    );
  }

  Future<bool> _loadAdultEligibility() async {
    try {
      await ProfileService.instance.initialize();
      return AdultEligibility.isEligibleMember(
        ProfileService.instance.cachedProfile?.userProfile?.dateOfBirthPrivate,
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> _navigateNext() async {
    if (!mounted || _navigated) return;
    _navigated = true;

    if (AuthService.instance.isPasswordRecoveryPending &&
        AuthService.instance.isAuthenticated) {
      Navigator.pushReplacementNamed(context, RouteNames.resetPassword);
      return;
    }

    if (!AuthService.instance.isAuthenticated) {
      Navigator.pushReplacementNamed(context, RouteNames.welcome);
      return;
    }

    bool profileComplete = false;
    bool adultEligible = false;
    try {
      profileComplete =
          await (_profileCompleteFuture ??
              DatabaseService.instance.isProfileComplete());
      adultEligible =
          await (_adultEligibilityFuture ?? _loadAdultEligibility());
    } catch (_) {
      profileComplete = false;
      adultEligible = false;
    }
    if (!mounted) return;
    Navigator.pushReplacementNamed(
      context,
      adultEligible && profileComplete
          ? RouteNames.mainShell
          : RouteNames.onboardingFlow,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _navigationTimer?.cancel();
    _entranceController.dispose();
    _universeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _splashBackground,
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _universeController,
            builder: (context, _) => CustomPaint(
              key: const ValueKey('splash-galaxy-background'),
              painter: LightUniversePainter(
                progress: _universeController.value,
                reduceMotion: _reduceMotion,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxHeight < 620;
                const horizontalPadding = 20.0;
                final availableWidth = math.max(
                  0.0,
                  constraints.maxWidth - horizontalPadding * 2,
                );
                final logoWidth = math.min(
                  availableWidth * 0.64,
                  isCompact ? 170.0 : 210.0,
                );
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                  ),
                  child: Column(
                    children: [
                      SizedBox(height: isCompact ? 28 : 46),
                      FadeTransition(
                        opacity: _logoOpacity,
                        child: ScaleTransition(
                          scale: _logoScale,
                          child: Image.asset(
                            AssetConstants.logo,
                            width: logoWidth,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                            semanticLabel: 'VYOM logo',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FadeTransition(
                        opacity: _logoOpacity,
                        child: Text(
                          'CONNECT  \u00B7  SHARE  \u00B7  BELONG',
                          textAlign: TextAlign.center,
                          style:
                              AppTextStyles.labelSm(
                                color: const Color(0xFF64748B),
                              ).copyWith(
                                letterSpacing: 2.4,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      SizedBox(height: isCompact ? 6 : 12),
                      Expanded(
                        flex: 6,
                        child: FadeTransition(
                          opacity: _galaxyOpacity,
                          child: AnimatedBuilder(
                            animation: _universeController,
                            builder: (context, _) => CustomPaint(
                              painter: GalaxyPainter(
                                rotationProgress: _universeController.value,
                                glowProgress:
                                    (_universeController.value * 5) % 1,
                                reduceMotion: _reduceMotion,
                                centered: true,
                                lightSurface: true,
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                      ),
                      FadeTransition(
                        opacity: _taglineOpacity,
                        child: Column(
                          children: [
                            Container(
                              width: 44,
                              height: 3,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF326DBB),
                                    Color(0xFF7C3AED),
                                    Color(0xFFEC4899),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            SizedBox(height: isCompact ? 12 : 16),
                            Text(
                              'Your universe. Your connections.',
                              textAlign: TextAlign.center,
                              style:
                                  AppTextStyles.headlineSm(
                                    color: const Color(0xFF0F172A),
                                  ).copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Meaningful people, real moments.',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodyMd(
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: isCompact ? 18 : 28),
                      if (_profileCheckPending)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: Semantics(
                            label: 'Restoring your session',
                            child: _reduceMotion
                                ? const Icon(
                                    Icons.more_horiz,
                                    color: _brandBlue,
                                    size: 24,
                                  )
                                : const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: _brandBlue,
                                    ),
                                  ),
                          ),
                        )
                      else
                        const SizedBox(height: 24),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
