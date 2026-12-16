import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/routes/route_names.dart';
import 'package:vyom/features/trust/screens/safety_companion_screen.dart';

void main() {
  testWidgets(
    'safety companion opens manual live date mode without a fake check-in',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: const SafetyCompanionScreen(),
          routes: {
            RouteNames.liveDateMode: (_) =>
                const Scaffold(body: Text('Manual live date plan')),
          },
        ),
      );

      expect(find.text('NO SAFETY SESSION ACTIVE'), findsOneWidget);
      expect(
        find.textContaining('No date or check-in is active.'),
        findsOneWidget,
      );
      expect(find.text('I Am Safe & Comfortable'), findsNothing);

      await tester.tap(find.text('Open Manual Live Date Mode'));
      await tester.pumpAndSettle();

      expect(find.text('Manual live date plan'), findsOneWidget);
    },
  );
}
