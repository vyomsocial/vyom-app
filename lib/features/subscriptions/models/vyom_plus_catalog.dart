import '../../../core/routes/route_names.dart';
import '../../../core/services/billing_service.dart';

class VyomPlusPlanSpec {
  const VyomPlusPlanSpec({
    required this.tier,
    required this.basePlanId,
    required this.name,
    required this.fallbackMonthlyPriceLabel,
    required this.tagline,
    required this.monthlyBoosts,
    required this.monthlyCallCredits,
    required this.canApplyForVerifiedBadge,
    required this.benefits,
    this.isMostPopular = false,
  });

  final VyomPlusTier tier;
  final String basePlanId;
  final String name;
  final String fallbackMonthlyPriceLabel;
  final String tagline;
  final int monthlyBoosts;
  final int monthlyCallCredits;
  final bool canApplyForVerifiedBadge;
  final List<String> benefits;
  final bool isMostPopular;
}

abstract class VyomPlusCatalog {
  static const List<VyomPlusPlanSpec> plans = [
    VyomPlusPlanSpec(
      tier: VyomPlusTier.essential,
      basePlanId: BillingService.essentialBasePlanId,
      name: 'Essential',
      fallbackMonthlyPriceLabel: '₹149/mo',
      tagline: 'Enhanced discovery & monthly boosts',
      monthlyBoosts: 1,
      monthlyCallCredits: 30,
      canApplyForVerifiedBadge: false,
      benefits: [
        'Enhanced Discover recommendations',
        'Basic Profile Insights',
        'Basic Profile Studio customization',
        'More SoulMatch insights',
        '1 Profile Boost per month',
        '30 Call Credits per month',
        'Essential membership badge',
      ],
    ),
    VyomPlusPlanSpec(
      tier: VyomPlusTier.pro,
      basePlanId: BillingService.proBasePlanId,
      name: 'Pro',
      fallbackMonthlyPriceLabel: '₹499/mo',
      tagline: 'Full insights, private discovery & Verified eligibility',
      monthlyBoosts: 3,
      monthlyCallCredits: 150,
      canApplyForVerifiedBadge: true,
      isMostPopular: true,
      benefits: [
        'Everything in Essential',
        'Advanced Match Insights',
        '5-Axis Chemistry Radar',
        'Personality Archetypes & Love Languages',
        'Private Discovery Mode',
        'Smart Date Planner & Travel Discovery',
        'Advanced Profile Insights',
        '3 Profile Boosts per month',
        '150 Call Credits per month',
        'Pro membership badge',
        'Eligible to apply for VYOM Verified Profile Badge',
      ],
    ),
    VyomPlusPlanSpec(
      tier: VyomPlusTier.elite,
      basePlanId: BillingService.eliteBasePlanId,
      name: 'Elite',
      fallbackMonthlyPriceLabel: '₹799/mo',
      tagline: 'VIP experiences, priority discovery & maximum credits',
      monthlyBoosts: 5,
      monthlyCallCredits: 300,
      canApplyForVerifiedBadge: true,
      benefits: [
        'Everything in Pro',
        'VIP Discover experiences & VIP Events',
        'Advanced Profile Studio',
        'VYOM Wrapped & deep personality insights',
        'Priority profile discovery',
        '5 Profile Boosts per month',
        '300 Call Credits per month',
        'Elite membership badge',
        'Eligible to apply for VYOM Verified Profile Badge',
      ],
    ),
  ];

  static VyomPlusPlanSpec specForTier(VyomPlusTier tier) {
    return plans.firstWhere(
      (p) => p.tier == tier,
      orElse: () => plans[1],
    );
  }

  /// Maps Discover routes to their minimum required VYOM Plus tier.
  /// Returns null for free/social/safety routes.
  static VyomPlusTier? requiredTierForDiscoverRoute(String route) {
    switch (route) {
      case RouteNames.profileInsights:
      case RouteNames.profileStudio:
      case RouteNames.soulmatchHome:
      case RouteNames.aiRecommended:
        return VyomPlusTier.essential;
      case RouteNames.advancedMatchInsights:
      case RouteNames.chemistryRadar:
      case RouteNames.loveLanguages:
      case RouteNames.privateDiscoveryMode:
      case RouteNames.datePlanner:
      case RouteNames.travelMode:
        return VyomPlusTier.pro;
      case RouteNames.vipEvents:
      case RouteNames.vyomWrapped:
      case RouteNames.concierge:
        return VyomPlusTier.elite;
      default:
        return null;
    }
  }

  static bool entitlementMeetsRequirement(
    VyomEntitlement entitlement,
    VyomPlusTier required,
  ) {
    if (required == VyomPlusTier.free) return true;
    if (!entitlement.isActive) return false;
    return entitlement.plusTier.index >= required.index;
  }
}
