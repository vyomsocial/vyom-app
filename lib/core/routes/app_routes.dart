import 'package:flutter/material.dart';

import '../../features/auth/screens/reset_password_screen.dart';
import '../../features/auth/screens/selfie_verification_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/auth/screens/welcome_screen.dart';
import '../../features/profile/screens/blocked_users_screen.dart';
import '../../features/profile/screens/claim_barg_profile_screen.dart';
import '../../features/call/screens/discreet_exit_screen.dart';
import '../../features/call/screens/call_history_screen.dart';
import '../../features/call/screens/video_call_screen.dart';
import '../../features/call/screens/voice_call_screen.dart';
import '../../features/chat/screens/conversation_games_screen.dart';
import '../../features/chat/screens/individual_chat_screen.dart';
import '../../features/codex/screens/codex_screen.dart';
import '../../features/community/models/community_feed_post_model.dart';
import '../../features/community/screens/circle_detail_screen.dart';
import '../../features/community/screens/create_post_screen.dart';
import '../../features/community/screens/vip_events_screen.dart';
import '../../features/connections/screens/double_date_screen.dart';
import '../../features/connections/screens/mystery_match_screen.dart';
import '../../features/connections/screens/profile_stories_screen.dart';
import '../../features/connections/screens/question_before_like_screen.dart';
import '../../features/connections/screens/speed_dating_screen.dart';
import '../../features/date_planner/screens/date_confirmation_screen.dart';
import '../../features/date_planner/screens/date_planner_screen.dart';
import '../../features/date_planner/screens/date_vault_screen.dart';
import '../../features/date_planner/screens/live_date_mode_screen.dart';
import '../../features/date_planner/screens/post_date_debrief_screen.dart';
import '../../features/date_planner/services/geoapify_place_service.dart';
import '../../features/discover/screens/ai_recommended_matches_screen.dart';
import '../../features/discover/screens/blind_match_screen.dart';
import '../../features/discover/screens/secret_crush_screen.dart';
import '../../features/discover/screens/travel_mode_screen.dart';
import '../../features/swipe/screens/vyom_swipe_matches_screen.dart';
import '../../features/swipe/screens/vyom_swipe_screen.dart';
import '../../features/elite/screens/experiences_hub_screen.dart';
import '../../features/experiences/screens/advanced_match_insights_screen.dart';
import '../../features/experiences/screens/concierge_screen.dart';
import '../../features/experiences/screens/date_journal_screen.dart';
import '../../features/experiences/screens/daily_question_screen.dart';
import '../../features/experiences/screens/love_languages_screen.dart';
import '../../features/experiences/screens/private_discovery_mode_screen.dart';
import '../../features/experiences/screens/profile_insights_screen.dart';
import '../../features/experiences/screens/profile_studio_screen.dart';
import '../../features/experiences/screens/shared_interest_rooms_screen.dart';
import '../../features/experiences/screens/travel_wishlist_screen.dart';
import '../../features/experiences/screens/voice_personality_screen.dart';
import '../../features/experiences/screens/vyom_wrapped_screen.dart';
import '../../features/help/screens/help_center_screen.dart';
import '../../features/main_shell.dart';
import '../../features/notifications/screens/notifications_screen.dart';
import '../../features/onboarding/screens/create_profile_wizard_screen.dart';
import '../../features/onboarding/screens/onboarding_flow_screen.dart';
import '../../features/personality/screens/personality_assessment_intro_screen.dart';
import '../../features/personality/screens/personality_quiz_flow_screen.dart';
import '../../features/personality/screens/personality_results_screen.dart';
import '../../features/privacy/screens/privacy_center_screen.dart';
import '../../features/profile/screens/astrology_heatmap_screen.dart';
import '../../features/profile/screens/chemistry_quiz_screen.dart';
import '../../features/profile/screens/edit_profile_screen.dart';
import '../../features/profile/screens/profile_detail_screen.dart';
import '../../features/profile/screens/profile_management_screen.dart';
import '../../features/profile/screens/profile_media_detail_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/profile/screens/public_profile_view_screen.dart';
import '../../features/vibe/screens/video_upload_screen.dart';
import '../../features/safety/screens/report_user_screen.dart';
import '../../features/safety/screens/trust_center_screen.dart';
import '../../features/safety/screens/trusted_contacts_screen.dart';
import '../../features/search/screens/universal_search_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../features/soulmatch/screens/chemistry_radar_screen.dart';
import '../../features/soulmatch/screens/match_comparison_screen.dart';
import '../../features/soulmatch/screens/slow_dating_screen.dart';
import '../../features/soulmatch/screens/soulmatch_home_screen.dart';
import '../../features/soulmatch/screens/soulmatch_preferences_screen.dart';
import '../../features/subscriptions/screens/paywall_screen.dart';
import '../../features/subscriptions/screens/subscription_tiers_screen.dart';
import '../../features/trust/screens/safety_companion_screen.dart';
import '../../features/trust/screens/verified_profile_screen.dart';
import '../../features/trust/screens/video_verification_screen.dart';
import '../../features/virtual_date/screens/shared_dreams_screen.dart';
import '../../features/virtual_date/screens/virtual_date_home_screen.dart';
import '../../features/vyom_ai/screens/ai_chat_assistant_screen.dart';
import '../../features/vyom_ai/screens/ai_profile_optimizer_screen.dart';
import '../widgets/adult_only_route_gate.dart';
import '../../models/chat_model.dart';
import '../../models/profile_media_item.dart';
import '../../models/profile_model.dart';
import '../services/auth_service.dart';
import 'route_names.dart';

/// Centralized Application Route Generator
abstract class AppRoutes {
  @visibleForTesting
  static bool? testAuthOverride;

  @visibleForTesting
  static bool? testAdultEligibilityOverride;

  @visibleForTesting
  static bool requiresAdultOnlyRoute(String? name) =>
      _adultOnlyDatingRoutes.contains(name);

  static const Set<String> _publicRoutes = {
    RouteNames.initial,
    RouteNames.splash,
    RouteNames.welcome,
    RouteNames.codex,
    RouteNames.helpCenter,
  };

  static const Set<String> _authEntryRoutes = {RouteNames.welcome};

  // These routes are needed to establish eligibility or reach safety/help
  // information. Every dating/social feature route is gated below.
  static const Set<String> _adultOnlyDatingRoutes = {
    RouteNames.discover,
    RouteNames.subscriptions,
    RouteNames.subscriptionTiers,
    RouteNames.chemistryQuiz,
    RouteNames.synastryHeatmap,
    RouteNames.callHistory,
    RouteNames.voiceCall,
    RouteNames.videoCall,
    RouteNames.discreetExit,
    RouteNames.voicePersonality,
    RouteNames.vipEvents,
    RouteNames.dateConfirmation,
    RouteNames.dateVault,
    RouteNames.dateDebrief,
    RouteNames.liveDateMode,
    RouteNames.postDateDebrief,
    RouteNames.aiRecommended,
    RouteNames.matchComparison,
    RouteNames.soulmatchPreferences,
    RouteNames.blindMatch,
    RouteNames.secretCrush,
    RouteNames.travelMode,
    RouteNames.travelWishlist,
    RouteNames.speedDating,
    RouteNames.vyomSwipe,
    RouteNames.vyomSwipeMatches,
    RouteNames.doubleDate,
    RouteNames.datePlanner,
    RouteNames.slowDating,
    RouteNames.soulmatchHome,
    RouteNames.chemistryRadar,
    RouteNames.mysteryMatch,
    RouteNames.questionBeforeLike,
    RouteNames.virtualDateHome,
    RouteNames.sharedDreams,
    RouteNames.dateJournal,
    RouteNames.loveLanguages,
    RouteNames.concierge,
    RouteNames.experiencesHub,
    RouteNames.advancedMatchInsights,
    RouteNames.privateDiscoveryMode,
  };

  static const Set<String> _adultGateExemptRoutes = {
    RouteNames.initial,
    RouteNames.splash,
    RouteNames.welcome,
    RouteNames.resetPassword,
    RouteNames.onboarding,
    RouteNames.onboardingFlow,
    RouteNames.codex,
    RouteNames.trustCenter,
    RouteNames.reportUser,
    RouteNames.helpCenter,
  };

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final isAuthenticated =
        testAuthOverride ?? AuthService.instance.isAuthenticated;
    final routeName = settings.name;

    if (routeName == RouteNames.resetPassword) {
      if (!isAuthenticated) {
        return _buildRoute(
          const WelcomeScreen(),
          const RouteSettings(name: RouteNames.welcome),
        );
      }
      return _buildRoute(const ResetPasswordScreen(), settings);
    }

    if (!isAuthenticated && !_publicRoutes.contains(routeName)) {
      return _buildRoute(
        const WelcomeScreen(),
        const RouteSettings(name: RouteNames.welcome),
      );
    }

    if (isAuthenticated && _authEntryRoutes.contains(routeName)) {
      if (AuthService.instance.isPasswordRecoveryPending) {
        return _buildRoute(
          const ResetPasswordScreen(),
          const RouteSettings(name: RouteNames.resetPassword),
        );
      }
      return _buildRoute(
        const SplashScreen(),
        const RouteSettings(name: RouteNames.splash),
      );
    }

    switch (routeName) {
      case RouteNames.initial:
      case RouteNames.splash:
        return _buildRoute(const SplashScreen(), settings);

      case RouteNames.welcome:
        return _buildRoute(const WelcomeScreen(), settings);

      case RouteNames.onboarding:
      case RouteNames.onboardingFlow:
        final initialStep = _intArgument(settings, fallback: 1);
        return _buildRoute(
          OnboardingFlowScreen(initialStep: initialStep),
          settings,
        );

      case RouteNames.selfieVerification:
        return _buildRoute(const SelfieVerificationScreen(), settings);

      case RouteNames.mainShell:
        final initialIndex = _intArgument(settings, fallback: 0);
        return _buildRoute(MainShell(initialIndex: initialIndex), settings);

      case RouteNames.discover:
        return _buildRoute(const MainShell(initialIndex: 0), settings);

      case RouteNames.explore:
        return _buildRoute(const MainShell(initialIndex: 1), settings);

      case RouteNames.chats:
        return _buildRoute(const MainShell(initialIndex: 2), settings);

      case RouteNames.vyomAi:
        return _buildRoute(const MainShell(initialIndex: 3), settings);

      case RouteNames.community:
        return _buildRoute(const MainShell(initialIndex: 4), settings);

      case RouteNames.vibe:
        return _buildRoute(const MainShell(initialIndex: 5), settings);

      case RouteNames.videoUpload:
        return _buildRoute(const VideoUploadScreen(), settings);

      case RouteNames.profile:
        return _buildRoute(const ProfileScreen(), settings);

      case RouteNames.profileDetail:
        final profile = settings.arguments;
        return _buildRoute(
          ProfileDetailScreen(
            profile: profile is ProfileModel ? profile : null,
          ),
          settings,
        );

      case RouteNames.profileMediaDetail:
        final item = settings.arguments;
        if (item is ProfileMediaItem) {
          return _buildRoute(ProfileMediaDetailScreen(item: item), settings);
        }
        return _buildRoute(const MainShell(), settings);

      case RouteNames.chatConversation:
        final args = settings.arguments;
        if (args is ChatThreadModel) {
          return _buildRoute(
            IndividualChatScreen(
              conversationId: args.id,
              partnerId: args.partnerId,
              partnerName: args.senderName,
              partnerAvatarUrl: args.avatarUrl,
              partnerAge: args.senderAge,
              partnerIsVerified: args.isVerified,
              partnerIsOfficial: args.isOfficial,
              partnerIsPremium: args.isPremium,
              initialIsOnline: args.isOnline,
              initialLastSeenAt: args.lastSeenAt,
            ),
            settings,
          );
        }
        if (args is Map<String, dynamic>) {
          return _buildRoute(
            IndividualChatScreen(
              conversationId:
                  args['conversationId']?.toString() ??
                  args['chatId']?.toString(),
              partnerId: args['partnerId']?.toString() ?? '',
              partnerName: args['partnerName']?.toString() ?? 'VYOM Member',
              partnerAvatarUrl: args['partnerAvatarUrl']?.toString() ?? '',
              partnerAge: (args['partnerAge'] as num?)?.toInt() ?? 0,
              partnerIsVerified: args['partnerIsVerified'] == true,
              partnerIsOfficial: args['partnerIsOfficial'] == true,
              partnerIsPremium: args['partnerIsPremium'] == true,
            ),
            settings,
          );
        }
        return _buildRoute(const MainShell(initialIndex: 2), settings);

      case RouteNames.voiceCall:
        final arguments = settings.arguments;
        if (arguments is Map &&
            arguments['callId'] != null &&
            arguments['remoteUserId'] != null) {
          return _buildRoute(
            VoiceCallScreen(
              callId: arguments['callId'].toString(),
              conversationId: arguments['conversationId']?.toString() ?? '',
              remoteUserId: arguments['remoteUserId'].toString(),
              remoteName: arguments['remoteName']?.toString() ?? 'VYOM Member',
              avatarUrl: arguments['avatarUrl']?.toString() ?? '',
              isCaller: arguments['isCaller'] == true,
            ),
            settings,
          );
        }
        return _buildRoute(const MainShell(initialIndex: 2), settings);

      case RouteNames.callHistory:
        return _buildRoute(const CallHistoryScreen(), settings);

      case RouteNames.videoCall:
        final arguments = settings.arguments;
        if (arguments is Map &&
            arguments['callId'] != null &&
            arguments['remoteUserId'] != null) {
          return _buildRoute(
            VideoCallScreen(
              callId: arguments['callId'].toString(),
              conversationId: arguments['conversationId']?.toString() ?? '',
              remoteUserId: arguments['remoteUserId'].toString(),
              remoteName: arguments['remoteName']?.toString() ?? 'VYOM Member',
              avatarUrl: arguments['avatarUrl']?.toString() ?? '',
              isCaller: arguments['isCaller'] == true,
            ),
            settings,
          );
        }
        return _buildRoute(const MainShell(initialIndex: 2), settings);

      case RouteNames.discreetExit:
        return _buildRoute(const DiscreetExitScreen(), settings);

      case RouteNames.synastryHeatmap:
        final argument = settings.arguments;
        return _buildRoute(
          AstrologyHeatmapScreen(
            profile: argument is ProfileModel ? argument : null,
          ),
          settings,
        );

      case RouteNames.chemistryQuiz:
        return _buildRoute(const ChemistryQuizScreen(), settings);

      case RouteNames.vipEvents:
        return _buildRoute(const VipEventsScreen(), settings);

      case RouteNames.datePlanner:
        final arguments = settings.arguments;
        if (arguments is DatePlace) {
          return _buildRoute(
            DatePlannerScreen(initialPlace: arguments),
            settings,
          );
        }
        final invitation = arguments is Map ? arguments : const {};
        return _buildRoute(
          DatePlannerScreen(
            initialRecipientId: invitation['partnerId']?.toString(),
            initialRecipientName: invitation['partnerName']?.toString(),
            initialPlace: invitation['initialPlace'] is DatePlace
                ? invitation['initialPlace'] as DatePlace
                : null,
          ),
          settings,
        );

      case RouteNames.dateConfirmation:
        final arguments = settings.arguments;
        return _buildRoute(
          DateConfirmationScreen(
            invitation: arguments is Map
                ? Map<String, dynamic>.from(arguments)
                : const {},
          ),
          settings,
        );

      case RouteNames.dateVault:
        return _buildRoute(const DateVaultScreen(), settings);

      case RouteNames.liveDateMode:
        return _buildRoute(const LiveDateModeScreen(), settings);

      case RouteNames.postDateDebrief:
      case RouteNames.dateDebrief:
        return _buildRoute(const PostDateDebriefScreen(), settings);

      case RouteNames.aiRecommended:
        return _buildRoute(const AiRecommendedMatchesScreen(), settings);

      case RouteNames.profileManagement:
        return _buildRoute(const ProfileManagementScreen(), settings);

      case RouteNames.subscriptions:
        return _buildRoute(const PaywallScreen(), settings);

      case RouteNames.subscriptionTiers:
        return _buildRoute(const SubscriptionTiersScreen(), settings);

      case RouteNames.settings:
        return _buildRoute(const SettingsScreen(), settings);

      case RouteNames.blockedUsers:
        return _buildRoute(const BlockedUsersScreen(), settings);

      case RouteNames.claimBargProfile:
        return _buildRoute(const ClaimBargProfileScreen(), settings);

      case RouteNames.codex:
        return _buildRoute(const CodexScreen(initialTab: 0), settings);

      case RouteNames.safety:
        return _buildRoute(const CodexScreen(initialTab: 1), settings);

      case RouteNames.privacy:
        return _buildRoute(const CodexScreen(initialTab: 2), settings);

      // Advanced Expansion Routes
      case RouteNames.soulmatchHome:
        return _buildRoute(const SoulMatchHomeScreen(), settings);

      case RouteNames.matchComparison:
        return _buildRoute(const MatchComparisonScreen(), settings);

      case RouteNames.soulmatchPreferences:
        return _buildRoute(const SoulMatchPreferencesScreen(), settings);

      case RouteNames.personalityIntro:
        return _buildRoute(const PersonalityAssessmentIntroScreen(), settings);

      case RouteNames.personalityQuizFlow:
        return _buildRoute(const PersonalityQuizFlowScreen(), settings);

      case RouteNames.personalityResults:
        return _buildRoute(const PersonalityResultsScreen(), settings);

      case RouteNames.aiChatAssistant:
        return _buildRoute(const AiChatAssistantScreen(), settings);

      case RouteNames.aiProfileOptimizer:
        return _buildRoute(const AiProfileOptimizerScreen(), settings);

      case RouteNames.blindMatch:
        return _buildRoute(const BlindMatchScreen(), settings);

      case RouteNames.secretCrush:
        return _buildRoute(const SecretCrushScreen(), settings);

      case RouteNames.travelMode:
        return _buildRoute(const TravelModeScreen(), settings);

      case RouteNames.conversationGames:
        final args = settings.arguments;
        if (args is Map) {
          return _buildRoute(
            ConversationGamesScreen(
              partnerId: args['partnerId']?.toString(),
              partnerName: args['partnerName']?.toString(),
              conversationId: args['conversationId']?.toString(),
            ),
            settings,
          );
        }
        return _buildRoute(const ConversationGamesScreen(), settings);

      case RouteNames.virtualDateHome:
        return _buildRoute(const VirtualDateHomeScreen(), settings);

      case RouteNames.sharedDreams:
        return _buildRoute(const SharedDreamsScreen(), settings);

      case RouteNames.circleDetail:
        return _buildRoute(const CircleDetailScreen(), settings);

      case RouteNames.createPost:
        final args = settings.arguments;
        if (args is Map<String, dynamic>) {
          return _buildRoute(
            CreatePostScreen(
              postType: args['postType'] is PostType
                  ? args['postType'] as PostType
                  : PostType.standard,
              initialCommunityId: args['communityId']?.toString(),
              destination: args['destination'] is PostPublishDestination
                  ? args['destination'] as PostPublishDestination
                  : PostPublishDestination.explore,
            ),
            settings,
          );
        }
        return _buildRoute(const CreatePostScreen(), settings);

      case RouteNames.trustCenter:
        return _buildRoute(const TrustCenterScreen(), settings);

      case RouteNames.trustedContacts:
        return _buildRoute(const TrustedContactsScreen(), settings);

      case RouteNames.reportUser:
        final args = settings.arguments;
        final reportedUserId = args is Map
            ? args['reportedUserId']?.toString()
            : null;
        final reportedUserName = args is Map
            ? args['reportedUserName']?.toString()
            : null;
        return _buildRoute(
          ReportUserScreen(
            reportedUserId: reportedUserId,
            reportedUserName: reportedUserName ?? 'Suspicious Profile',
          ),
          settings,
        );

      case RouteNames.privacyCenter:
        return _buildRoute(const PrivacyCenterScreen(), settings);

      case RouteNames.notifications:
        return _buildRoute(const NotificationsScreen(), settings);

      case RouteNames.helpCenter:
        return _buildRoute(const HelpCenterScreen(), settings);

      case RouteNames.universalSearch:
        return _buildRoute(const UniversalSearchScreen(), settings);

      // 5 Ecosystem Expansions
      case RouteNames.chemistryRadar:
        return _buildRoute(const ChemistryRadarScreen(), settings);

      case RouteNames.slowDating:
        return _buildRoute(const SlowDatingScreen(), settings);

      case RouteNames.speedDating:
        return _buildRoute(const SpeedDatingScreen(), settings);

      case RouteNames.vyomSwipe:
        return _buildRoute(const VyomSwipeScreen(), settings);

      case RouteNames.vyomSwipeMatches:
        return _buildRoute(const VyomSwipeMatchesScreen(), settings);

      case RouteNames.mysteryMatch:
        return _buildRoute(const MysteryMatchScreen(), settings);

      case RouteNames.doubleDate:
        return _buildRoute(const DoubleDateScreen(), settings);

      case RouteNames.questionBeforeLike:
        return _buildRoute(const QuestionBeforeLikeScreen(), settings);

      case RouteNames.profileStories:
        return _buildRoute(const ProfileStoriesScreen(), settings);

      case RouteNames.dateJournal:
        return _buildRoute(const DateJournalScreen(), settings);

      case RouteNames.travelWishlist:
        return _buildRoute(const TravelWishlistScreen(), settings);

      case RouteNames.loveLanguages:
        return _buildRoute(const LoveLanguagesScreen(), settings);

      case RouteNames.concierge:
        return _buildRoute(const ConciergeScreen(), settings);

      case RouteNames.videoVerification:
        return _buildRoute(const VideoVerificationScreen(), settings);

      case RouteNames.verifiedProfile:
        return _buildRoute(const VerifiedProfileScreen(), settings);

      case RouteNames.safetyCompanion:
        return _buildRoute(const SafetyCompanionScreen(), settings);

      case RouteNames.experiencesHub:
        return _buildRoute(const ExperiencesHubScreen(), settings);

      case RouteNames.createProfileWizard:
        return _buildRoute(const CreateProfileWizardScreen(), settings);

      case RouteNames.editProfile:
        final initialTab = _intArgument(settings, fallback: 0);
        return _buildRoute(
          EditProfileScreen(initialTabIndex: initialTab),
          settings,
        );

      case RouteNames.publicProfileView:
        return _buildRoute(const PublicProfileViewScreen(), settings);

      case RouteNames.voicePersonality:
        return _buildRoute(const VoicePersonalityScreen(), settings);

      case RouteNames.dailyQuestion:
        return _buildRoute(const DailyQuestionScreen(), settings);

      case RouteNames.sharedInterestRooms:
        return _buildRoute(const SharedInterestRoomsScreen(), settings);

      case RouteNames.vyomWrapped:
        return _buildRoute(const VyomWrappedScreen(), settings);

      case RouteNames.advancedMatchInsights:
        return _buildRoute(const AdvancedMatchInsightsScreen(), settings);

      case RouteNames.privateDiscoveryMode:
        return _buildRoute(const PrivateDiscoveryModeScreen(), settings);

      case RouteNames.profileInsights:
        return _buildRoute(const ProfileInsightsScreen(), settings);

      case RouteNames.profileStudio:
        return _buildRoute(const ProfileStudioScreen(), settings);

      default:
        return _buildRoute(
          isAuthenticated
              ? const MainShell(initialIndex: 0)
              : const WelcomeScreen(),
          settings,
        );
    }
  }

  static MaterialPageRoute<dynamic> _buildRoute(
    Widget screen,
    RouteSettings settings,
  ) {
    final isAuthenticated =
        testAuthOverride ?? AuthService.instance.isAuthenticated;
    final requiresAdultEligibility =
        isAuthenticated && !_adultGateExemptRoutes.contains(settings.name);
    final requiresAdultOnly = requiresAdultOnlyRoute(settings.name);
    return MaterialPageRoute(
      builder: (_) => requiresAdultEligibility
          ? AdultOnlyRouteGate(
              eligibilityOverride: testAdultEligibilityOverride,
              requireAdultOnly: requiresAdultOnly,
              child: screen,
            )
          : screen,
      settings: settings,
    );
  }

  static int _intArgument(RouteSettings settings, {required int fallback}) {
    final argument = settings.arguments;
    return argument is int ? argument : fallback;
  }
}
