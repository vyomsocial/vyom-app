import 'dart:math' as math;
import 'dart:ui';

/// Color palette for the VYOM cosmic splash experience.
abstract class CosmicPalette {
  static const Color primaryPurple = Color(0xFF40106C);
  static const Color deepSpace = Color(0xFF03020A);
  static const Color secondarySpace = Color(0xFF08051A);
  static const Color electricViolet = Color(0xFF8B35FF);
  static const Color neonPurple = Color(0xFFB66BFF);
  static const Color electricBlue = Color(0xFF286CFF);
  static const Color cyanGlow = Color(0xFF36CFFF);
  static const Color whiteText = Color(0xFFF8F6FF);
  static const Color mutedText = Color(0xFFB9B4CA);
}

/// Deterministic star particle in normalized [0..1] viewport coordinates.
class CosmicStar {
  final double nx;
  final double ny;
  final double radius;
  final double baseOpacity;
  final double twinkleSpeed;
  final double phaseOffset;
  final double driftX;
  final double driftY;
  final Color tint;

  const CosmicStar({
    required this.nx,
    required this.ny,
    required this.radius,
    required this.baseOpacity,
    required this.twinkleSpeed,
    required this.phaseOffset,
    required this.driftX,
    required this.driftY,
    required this.tint,
  });
}

/// Deterministic particle belonging to the spiral galaxy.
class GalaxyParticle {
  final double angle;
  final double normalizedRadius;
  final double size;
  final double opacity;
  final Color color;

  const GalaxyParticle({
    required this.angle,
    required this.normalizedRadius,
    required this.size,
    required this.opacity,
    required this.color,
  });
}

/// Deterministic city-light cluster point on the curved Earth night side.
class CityLight {
  final double angle; // Angle along the visible horizon arc
  final double radialDepth; // 0 = near rim, 1 = deeper into night side
  final double radius;
  final double intensity;
  final double phase;
  final Color color;

  const CityLight({
    required this.angle,
    required this.radialDepth,
    required this.radius,
    required this.intensity,
    required this.phase,
    required this.color,
  });
}

/// Pre-computed, immutable cosmic datasets so paint() allocates zero objects.
class CosmicSceneData {
  CosmicSceneData._();
  static final CosmicSceneData instance = CosmicSceneData._();

  late final List<CosmicStar> stars = _buildStars();
  late final List<GalaxyParticle> galaxyParticles = _buildGalaxyParticles();
  late final List<CityLight> cityLights = _buildCityLights();

  static List<CosmicStar> _buildStars() {
    final rng = math.Random(20261207);
    const tints = [
      CosmicPalette.whiteText,
      Color(0xFFE4D8FF),
      Color(0xFFCDE7FF),
      CosmicPalette.neonPurple,
    ];
    return List<CosmicStar>.generate(140, (i) {
      final isHero = i % 19 == 0;
      return CosmicStar(
        nx: rng.nextDouble(),
        ny: rng.nextDouble() * 0.84, // Keep above Earth horizon
        radius: isHero
            ? 1.5 + rng.nextDouble() * 0.8
            : 0.45 + rng.nextDouble() * 1.0,
        baseOpacity: isHero
            ? 0.65 + rng.nextDouble() * 0.3
            : 0.2 + rng.nextDouble() * 0.55,
        twinkleSpeed: 1.0 + rng.nextDouble() * 2.5,
        phaseOffset: rng.nextDouble() * 2 * math.pi,
        driftX: (rng.nextDouble() - 0.5) * 0.006,
        driftY: (rng.nextDouble() - 0.5) * 0.004,
        tint: tints[i % tints.length],
      );
    }, growable: false);
  }

  static List<GalaxyParticle> _buildGalaxyParticles() {
    final rng = math.Random(40106);
    const armCount = 4;
    const total = 420;
    const armColors = [
      CosmicPalette.whiteText,
      CosmicPalette.neonPurple,
      CosmicPalette.electricViolet,
      CosmicPalette.electricBlue,
      CosmicPalette.cyanGlow,
    ];

    return List<GalaxyParticle>.generate(total, (i) {
      final arm = i % armCount;
      // Bias density toward core while extending out to edge
      final t = math.pow(rng.nextDouble(), 1.35).toDouble();
      final baseArmAngle = (arm * 2 * math.pi) / armCount;
      final spiralTwist = t * 3.15 * math.pi;
      final spread = (rng.nextDouble() - 0.5) * (0.28 + t * 0.55);
      final angle = baseArmAngle + spiralTwist + spread;

      final color = t < 0.2
          ? CosmicPalette.whiteText
          : armColors[(i + arm) % armColors.length];

      return GalaxyParticle(
        angle: angle,
        normalizedRadius: 0.06 + t * 0.94,
        size: t < 0.25
            ? 1.1 + rng.nextDouble() * 1.1
            : 0.55 + rng.nextDouble() * 1.15,
        opacity: (1.0 - t * 0.72) * (0.35 + rng.nextDouble() * 0.55),
        color: color,
      );
    }, growable: false);
  }

  static List<CityLight> _buildCityLights() {
    final rng = math.Random(36286);
    const colors = [
      Color(0xFFFFD89B),
      Color(0xFFFFB86B),
      Color(0xFF9DE4FF),
      Color(0xFFF8F6FF),
    ];
    // Cluster points around 5 metropolitan hubs along the night-side arc
    const hubAngles = [-0.28, -0.14, -0.02, 0.11, 0.25];
    final lights = <CityLight>[];
    for (var i = 0; i < 95; i++) {
      final hub = hubAngles[i % hubAngles.length];
      final spread = (rng.nextDouble() - 0.5) * 0.095;
      lights.add(
        CityLight(
          angle: hub + spread,
          radialDepth: 0.015 + rng.nextDouble() * 0.09,
          radius: 0.7 + rng.nextDouble() * 1.35,
          intensity: 0.35 + rng.nextDouble() * 0.65,
          phase: rng.nextDouble() * 2 * math.pi,
          color: colors[i % colors.length],
        ),
      );
    }
    return List<CityLight>.unmodifiable(lights);
  }
}
