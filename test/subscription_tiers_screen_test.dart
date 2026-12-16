import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/subscriptions/screens/paywall_screen.dart';
import 'package:vyom/features/subscriptions/screens/subscription_tiers_screen.dart';

void main() {
  testWidgets('upgrade explains billing is unavailable without subscribing', (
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

    final upgradeButton = find.text('Membership plans — Coming Soon');
    await tester.ensureVisible(upgradeButton);
    await tester.tap(upgradeButton);
    await tester.pump();

    expect(
      find.text(
        'Google Play billing is not available yet. No subscription was started.',
      ),
      findsOneWidget,
    );
    expect(find.byType(SubscriptionTiersScreen), findsOneWidget);
    expect(find.text('Previous page'), findsNothing);
    expect(find.textContaining('Subscribed'), findsNothing);
    expect(find.textContaining('\$49.99'), findsNothing);
  });

  testWidgets('paywall does not promise a purchase or recurring charge', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PaywallScreen()));
    await tester.pump();

    expect(
      find.textContaining(
        'Google Play Billing checkout requires Play Console product IDs & service account configuration.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Auto-renews'), findsNothing);
    expect(find.textContaining('£29.99'), findsNothing);

    await tester.tap(find.text('Refresh Entitlement Status'));
    await tester.pump();

    expect(
      find.textContaining('No active Play Store entitlement found.'),
      findsOneWidget,
    );
  });
}
