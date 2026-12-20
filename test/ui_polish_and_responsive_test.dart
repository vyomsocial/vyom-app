import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/theme/app_theme.dart';
import 'package:vyom/core/widgets/buttons/primary_button.dart';
import 'package:vyom/core/widgets/cards/vyom_card.dart';
import 'package:vyom/core/widgets/navigation/custom_bottom_nav_bar.dart';
import 'package:vyom/core/widgets/states/empty_state_view.dart';
import 'package:vyom/core/widgets/states/error_state_view.dart';
import 'package:vyom/features/swipe/models/swipe_profile.dart';
import 'package:vyom/features/swipe/screens/swipe_match_celebration_screen.dart';

void main() {
  group('VYOM UI Polish & Responsive Regression Tests', () {
    testWidgets(
      'PrimaryButton handles narrow width without RenderFlex overflow',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 140,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PrimaryButton(
                        label: 'Spark & Start Chatting Now',
                        icon: Icons.flash_on,
                        onPressed: () {},
                      ),
                      const SizedBox(height: 12),
                      PrimaryButton(
                        label: 'Secondary Long Action Label',
                        icon: Icons.star_outline,
                        isSecondary: true,
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'EmptyStateView and ErrorStateView fit compact viewports in light and dark themes',
      (tester) async {
        for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: SizedBox(
                  width: 320,
                  height: 220,
                  child: EmptyStateView(
                    title: 'Nothing Here Yet',
                    message: 'Profiles and activity will appear once loaded.',
                    actionLabel: 'Refresh',
                    onAction: () {},
                  ),
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: SizedBox(
                  width: 320,
                  height: 220,
                  child: ErrorStateView(onRetry: () {}),
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'CustomBottomNavBar and VyomCard render cleanly on 320px width',
      (tester) async {
        var tapped = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: MediaQuery(
              data: const MediaQueryData(size: Size(320, 640)),
              child: Scaffold(
                body: Center(
                  child: VyomCard(
                    onTap: () => tapped = true,
                    child: const Text('Card Content'),
                  ),
                ),
                bottomNavigationBar: CustomBottomNavBar(
                  currentIndex: 2,
                  unreadChatsCount: 120,
                  onTabSelected: (_) {},
                ),
              ),
            ),
          ),
        );

        expect(find.text('99+'), findsOneWidget);
        await tester.tap(find.text('Card Content'));
        expect(tapped, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SwipeMatchCelebrationScreen fits compact 552px height without overflow',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: MediaQuery(
              data: const MediaQueryData(size: Size(360, 552)),
              child: const SwipeMatchCelebrationScreen(
                profile: SwipeProfile(
                  id: '22222222-2222-4222-8222-222222222222',
                  name: 'Maya',
                  age: 26,
                ),
                conversationId: '33333333-3333-4333-8333-333333333333',
              ),
            ),
          ),
        );

        expect(find.text("It's a match!"), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
