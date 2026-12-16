import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/app.dart';
import 'package:vyom/features/chat/screens/chats_screen.dart';
import 'package:vyom/core/routes/app_routes.dart';
import 'package:vyom/core/routes/route_names.dart';
import 'package:vyom/features/auth/screens/splash_screen.dart';

void main() {
  testWidgets('VyomApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const VyomApp());
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('Your universe. Your connections.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1300));
  });

  testWidgets('chat inbox search can be cleared from the empty state', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const MaterialApp(home: ChatsScreen()));
    await tester.pump();
    final initialException = tester.takeException();
    expect(initialException, isNull, reason: 'initial inbox frame');
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull, reason: 'loaded inbox frame');

    expect(find.text('No conversations yet'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'someone');
    await tester.pump();
    expect(tester.takeException(), isNull, reason: 'search results frame');
    expect(find.text('No matches found'), findsOneWidget);

    await tester.tap(find.text('Clear Search'));
    await tester.pump();
    expect(tester.takeException(), isNull, reason: 'cleared search frame');
    expect(find.text('No conversations yet'), findsOneWidget);
  });

  test('invalid route arguments fall back instead of throwing', () {
    final settings = [
      RouteSettings(name: RouteNames.onboardingFlow, arguments: 'not a step'),
      RouteSettings(name: RouteNames.mainShell, arguments: 'not a tab'),
      RouteSettings(name: RouteNames.profileDetail, arguments: Object()),
      RouteSettings(name: RouteNames.profileMediaDetail, arguments: Object()),
      RouteSettings(name: RouteNames.editProfile, arguments: 'not a tab'),
    ];

    for (final routeSettings in settings) {
      expect(
        () => AppRoutes.onGenerateRoute(routeSettings),
        returnsNormally,
        reason: 'Route ${routeSettings.name} should tolerate bad arguments',
      );
    }
  });
}
