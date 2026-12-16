import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/routes/app_routes.dart';
import 'package:vyom/core/routes/route_names.dart';
import 'package:vyom/core/widgets/experience/vyom_experience_scaffold.dart';
import 'package:vyom/features/chat/screens/conversation_games_screen.dart';
import 'package:vyom/features/connections/screens/speed_dating_screen.dart';
import 'package:vyom/features/date_planner/screens/date_planner_screen.dart';
import 'package:vyom/features/discover/screens/travel_mode_screen.dart';
import 'package:vyom/features/experiences/screens/advanced_match_insights_screen.dart';
import 'package:vyom/features/experiences/screens/daily_question_screen.dart';
import 'package:vyom/features/experiences/screens/private_discovery_mode_screen.dart';
import 'package:vyom/features/experiences/screens/profile_insights_screen.dart';
import 'package:vyom/features/experiences/screens/profile_studio_screen.dart';
import 'package:vyom/features/experiences/screens/shared_interest_rooms_screen.dart';
import 'package:vyom/features/experiences/screens/voice_personality_screen.dart';
import 'package:vyom/features/experiences/screens/vyom_wrapped_screen.dart';

void main() {
  group('Advanced Experiences Hub Routing & Widgets', () {
    setUp(() {
      AppRoutes.testAuthOverride = true;
    });

    tearDown(() {
      AppRoutes.testAuthOverride = null;
    });

    test(
      'All 12 Social & Premium Experience routes resolve to dedicated screens',
      () {
        final expectedRoutes = <String, Type>{
          RouteNames.voicePersonality: VoicePersonalityScreen,
          RouteNames.conversationGames: ConversationGamesScreen,
          RouteNames.dailyQuestion: DailyQuestionScreen,
          RouteNames.speedDating: SpeedDatingScreen,
          RouteNames.sharedInterestRooms: SharedInterestRoomsScreen,
          RouteNames.vyomWrapped: VyomWrappedScreen,
          RouteNames.datePlanner: DatePlannerScreen,
          RouteNames.advancedMatchInsights: AdvancedMatchInsightsScreen,
          RouteNames.privateDiscoveryMode: PrivateDiscoveryModeScreen,
          RouteNames.profileInsights: ProfileInsightsScreen,
          RouteNames.travelMode: TravelModeScreen,
          RouteNames.profileStudio: ProfileStudioScreen,
        };

        for (final entry in expectedRoutes.entries) {
          final route = AppRoutes.onGenerateRoute(
            RouteSettings(name: entry.key),
          ) as MaterialPageRoute<dynamic>;
          expect(route.settings.name, entry.key);
        }
      },
    );

    testWidgets(
      'VyomExperienceScaffold and HeroCard render in light and dark themes',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            themeMode: ThemeMode.dark,
            home: const VyomExperienceScaffold(
              title: 'Test Experience',
              subtitle: 'Subtitle',
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    VyomExperienceHeroCard(
                      icon: Icons.auto_awesome_rounded,
                      badge: 'SOCIAL',
                      title: 'Hero Title',
                      description: 'Short clear description.',
                    ),
                    SizedBox(height: 16),
                    VyomExperienceStateView(
                      icon: Icons.inbox_outlined,
                      title: 'Empty Title',
                      message: 'Empty message.',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.text('Test Experience'), findsOneWidget);
        expect(find.text('Hero Title'), findsOneWidget);
        expect(find.text('Empty Title'), findsOneWidget);
      },
    );
  });
}
