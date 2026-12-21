import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/routes/app_routes.dart';
import 'package:vyom/core/routes/route_names.dart';

void main() {
  test(
    'dating and dating-subscription entry routes require adult eligibility',
    () {
      const adultRoutes = [
        RouteNames.discover,
        RouteNames.datePlanner,
        RouteNames.dateConfirmation,
        RouteNames.dateVault,
        RouteNames.dateDebrief,
        RouteNames.liveDateMode,
        RouteNames.postDateDebrief,
        RouteNames.discreetExit,
        RouteNames.soulmatchHome,
        RouteNames.soulmatchPreferences,
        RouteNames.matchComparison,
        RouteNames.aiRecommended,
        RouteNames.blindMatch,
        RouteNames.secretCrush,
        RouteNames.speedDating,
        RouteNames.doubleDate,
        RouteNames.chemistryRadar,
        RouteNames.questionBeforeLike,
        RouteNames.virtualDateHome,
        RouteNames.sharedDreams,
        RouteNames.subscriptions,
        RouteNames.subscriptionTiers,
        RouteNames.advancedMatchInsights,
        RouteNames.privateDiscoveryMode,
        RouteNames.voiceCall,
        RouteNames.videoCall,
        RouteNames.callHistory,
      ];

      for (final route in adultRoutes) {
        expect(
          AppRoutes.requiresAdultOnlyRoute(route),
          isTrue,
          reason: '$route must require adult eligibility',
        );
      }
    },
  );

  test('approved social routes remain available to eligible teens', () {
    const socialRoutes = [
      RouteNames.mainShell,
      RouteNames.explore,
      RouteNames.chats,
      RouteNames.community,
      RouteNames.vibe,
      RouteNames.profile,
      RouteNames.profileDetail,
      RouteNames.chatConversation,
    ];

    for (final route in socialRoutes) {
      expect(
        AppRoutes.requiresAdultOnlyRoute(route),
        isFalse,
        reason: '$route must not gate approved social access',
      );
    }
  });
}
