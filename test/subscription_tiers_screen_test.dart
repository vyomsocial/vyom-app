import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/subscriptions/screens/paywall_screen.dart';
import 'package:vyom/features/subscriptions/screens/subscription_tiers_screen.dart';

void main() {
  testWidgets('subscription tiers shows Play products without fake prices', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: const Text('Previous page'),
            floatingActionButton: FloatingActionButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SubscriptionTiersScreen(),
                  ),
                );
              },
              child: const Text('Open membership'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open membership'));
    await tester.pumpAndSettle();

    expect(find.byType(SubscriptionTiersScreen), findsOneWidget);
    expect(find.text('Google Play Products'), findsOneWidget);
    expect(find.text('VYOM Premium Subscription'), findsOneWidget);
    expect(find.text('Free account'), findsOneWidget);
    expect(find.text('Previous page'), findsNothing);
    expect(find.textContaining('Subscribed'), findsNothing);
    expect(find.textContaining('\$49.99'), findsNothing);
  });

  testWidgets('paywall does not promise a purchase or fabricated price', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PaywallScreen()));
    await tester.pump();

    expect(
      find.textContaining(
        'Prices and availability come directly from Google Play. Purchases activate only after server verification.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Auto-renews'), findsNothing);
    expect(find.textContaining('£29.99'), findsNothing);
  });
}
