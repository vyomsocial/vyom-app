import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyom/features/privacy/screens/privacy_center_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'privacy visibility settings persist instead of toggling locally',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: PrivacyCenterScreen()));
      await tester.pumpAndSettle();

      final approximateDistanceSwitch = find.ancestor(
        of: find.text('Approximate Distance Only'),
        matching: find.byType(SwitchListTile),
      );
      expect(
        tester.widget<SwitchListTile>(approximateDistanceSwitch).value,
        isTrue,
      );

      await tester.tap(approximateDistanceSwitch);
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const MaterialApp(home: PrivacyCenterScreen()));
      await tester.pumpAndSettle();

      final restoredSwitch = find.ancestor(
        of: find.text('Approximate Distance Only'),
        matching: find.byType(SwitchListTile),
      );
      expect(tester.widget<SwitchListTile>(restoredSwitch).value, isFalse);
      await tester.scrollUntilVisible(
        find.text('Let matches see when you have read their messages'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Let matches see when you have read their messages'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Protect sign-in with an authenticator app'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Protect sign-in with an authenticator app'),
        findsOneWidget,
      );
    },
  );

  testWidgets('privacy center exposes muted account management', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PrivacyCenterScreen()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('MUTED ACCOUNTS'),
      400,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('MUTED ACCOUNTS'), findsOneWidget);
  });
}
