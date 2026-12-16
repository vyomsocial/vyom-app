import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/discover/screens/secret_crush_screen.dart';

void main() {
  testWidgets('requires sign-in and does not show fabricated crushes', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SecretCrushScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Sign in to use Secret Crush.'), findsOneWidget);
    expect(find.textContaining('Elena Vance'), findsNothing);
    expect(find.textContaining('Maya Lin'), findsNothing);
  });
}
