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

/// Branded white Galaxy/Universe splash screen shown while the existing
/// session/profile route is restored. Leaves authentication and route
/// ownership in the existing services and named-route architecture.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _entranceController;
  late final AnimationController _universeController;
  late final AnimationController _exitController;

  late final Animation<double> _backgroundOpacity;
  late final Animation<double> _starsOpacity;
  late final Animation<double> _galaxyOpacity;
  late final Animation<double> _galaxyScale;
  late final Animation<double> _orbitOpacity;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;
  late final Animation<double> _taglineOpacity;
  late final Animation<double> _exitOpacity;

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
      duration: const Duration(milliseconds: 1350),
    );
    _universeController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );

    // 1. White background & ambient wash fade in
    _backgroundOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.22, curve: Curves.easeOut),
    );
    // 2. Small stars and cosmic particles appear
    _starsOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.08, 0.42, curve: Curves.easeOut),
    );
    // 3. Galaxy slowly emerges
    _galaxyOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.18, 0.62, curve: Curves.easeOut),
    );
    _galaxyScale = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.18, 0.68, curve: Curves.easeOutCubic),
      ),
    );
    // 4. Orbital ring fades in and rotates around the centered logo
    _orbitOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.28, 0.68, curve: Curves.easeOut),
    );
    // 5. Original VYOM logo appears with subtle scale and fade
    _logoOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.34, 0.76, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.32, 0.80, curve: Curves.easeOutCubic),
      ),
    );
    // 6. VYOM wordmark & tagline appear
    _taglineOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.58, 0.96, curve: Curves.easeOut),
    );
    // 7. Smooth exit transition to the initial screen
    _exitOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _exitController, curve: Curves.easeOut),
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
      Duration(milliseconds: reduceMotion ? 16 : 1650),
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

    String targetRoute;
    if (AuthService.instance.isPasswordRecoveryPending &&
        AuthService.instance.isAuthenticated) {
      targetRoute = RouteNames.resetPassword;
    } else if (!AuthService.instance.isAuthenticated) {
      targetRoute = RouteNames.welcome;
    } else {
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
      targetRoute = adultEligible && profileComplete
          ? RouteNames.mainShell
          : RouteNames.onboardingFlow;
    }

    if (!_reduceMotion && mounted) {
      await _exitController.forward();
    }
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, targetRoute);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _navigationTimer?.cancel();
    _entranceController.dispose();
    _universeController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _splashBackground,
      body: FadeTransition(
        opacity: _exitOpacity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: Listenable.merge([
                _universeController,
                _entranceController,
              ]),
              builder: (context, _) => CustomPaint(
                key: const ValueKey('splash-galaxy-background'),
                painter: LightUniversePainter(
                  progress: _universeController.value,
                  backgroundOpacity: _backgroundOpacity.value,
                  starsOpacity: _starsOpacity.value,
                  orbitOpacity: _orbitOpacity.value,
                  reduceMotion: _reduceMotion,
                ),
                child: const SizedBox.expand(),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isCompact = constraints.maxHeight < 620;
                  const horizontalPadding = 24.0;
                  final availableWidth = math.max(
                    0.0,
                    constraints.maxWidth - horizontalPadding * 2,
                  );
                  final logoWidth = math.min(
                    availableWidth * 0.54,
                    isCompact ? 168.0 : 216.0,
                  );
                  final orbitSize = math.min(
                    availableWidth * 0.88,
                    isCompact ? 240.0 : 320.0,
                  );

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: Center(
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Positioned.fill(
                                  child: FadeTransition(
                                    opacity: _galaxyOpacity,
                                    child: ScaleTransition(
                                      scale: _galaxyScale,
                                      child: AnimatedBuilder(
                                        animation: _universeController,
                                        builder: (context, _) => CustomPaint(
                                          painter: GalaxyPainter(
                                            rotationProgress:
                                                _universeController.value,
                                            glowProgress:
                                                (_universeController.value * 5) %
                                                    1,
                                            reduceMotion: _reduceMotion,
                                            centered: true,
                                            lightSurface: true,
                                          ),
                                          child: const SizedBox.expand(),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                FadeTransition(
                                  opacity: _orbitOpacity,
                                  child: AnimatedBuilder(
                                    animation: _universeController,
                                    builder: (context, _) => CustomPaint(
                                      key: const ValueKey(
                                        'splash-orbital-ring',
                                      ),
                                      size: Size.square(orbitSize),
                                      painter: _LogoOrbitRingPainter(
                                        progress: _universeController.value,
                                        reduceMotion: _reduceMotion,
                                      ),
                                    ),
                                  ),
                                ),
                                FadeTransition(
                                  opacity: _logoOpacity,
                                  child: ScaleTransition(
                                    scale: _logoScale,
                                    child: Image.asset(
                                      AssetConstants.logo,
                                      key: const ValueKey('splash-vyom-logo'),
                                      width: logoWidth,
                                      fit: BoxFit.contain,
                                      filterQuality: FilterQuality.high,
                                      semanticLabel: 'VYOM logo',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        FadeTransition(
                          opacity: _taglineOpacity,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 44,
                                height: 3,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      _brandBlue,
                                      Color(0xFF7C3AED),
                                      Color(0xFF06B6D4),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              SizedBox(height: isCompact ? 10 : 14),
                              Text(
                                'CONNECT  \u00B7  SHARE  \u00B7  BELONG',
                                textAlign: TextAlign.center,
                                style:
                                    AppTextStyles.labelSm(
                                      color: _brandBlue,
                                    ).copyWith(
                                      letterSpacing: 2.2,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              SizedBox(height: isCompact ? 6 : 8),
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
                              const SizedBox(height: 4),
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
                        SizedBox(height: isCompact ? 16 : 24),
                        if (_profileCheckPending)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 20),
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
                          SizedBox(height: isCompact ? 16 : 24),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Paints a tilted orbital ring with a glowing cosmic node smoothly rotating
/// around the centered original VYOM logo.
class _LogoOrbitRingPainter extends CustomPainter {
  final double progress;
  final bool reduceMotion;

  const _LogoOrbitRingPainter({
    required this.progress,
    required this.reduceMotion,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final rx = size.width * 0.46;
    final ry = size.height * 0.25;
    final angle = reduceMotion ? 0.65 : progress * 2 * math.pi;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.22);

    // Primary gradient orbital ring
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: rx * 2,
      height: ry * 2,
    );
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        transform: GradientRotation(angle),
        colors: [
          _brandBlue.withValues(alpha: 0.55),
          const Color(0xFF06B6D4).withValues(alpha: 0.42),
          const Color(0xFFA78BFA).withValues(alpha: 0.28),
          _brandBlue.withValues(alpha: 0.12),
          _brandBlue.withValues(alpha: 0.55),
        ],
      ).createShader(rect);
    canvas.drawOval(rect, ringPaint);

    // Subtle secondary counter-tilted ring
    canvas.save();
    canvas.rotate(0.42);
    final secondaryPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = const Color(0xFF7C3AED).withValues(alpha: 0.16);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: rx * 1.84,
        height: ry * 1.72,
      ),
      secondaryPaint,
    );
    canvas.restore();

    // Smoothly orbiting primary satellite dot
    final dotPos = Offset(math.cos(angle) * rx, math.sin(angle) * ry);
    canvas.drawCircle(
      dotPos,
      5.5,
      Paint()
        ..color = _brandBlue.withValues(alpha: 0.24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(
      dotPos,
      2.6,
      Paint()..color = _brandBlue,
    );

    // Opposite turquoise accent node
    final oppositePos = Offset(
      math.cos(angle + math.pi) * rx,
      math.sin(angle + math.pi) * ry,
    );
    canvas.drawCircle(
      oppositePos,
      2.0,
      Paint()..color = const Color(0xFF06B6D4).withValues(alpha: 0.85),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LogoOrbitRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.reduceMotion != reduceMotion;
}
