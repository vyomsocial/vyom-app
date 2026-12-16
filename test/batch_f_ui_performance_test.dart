import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/connectivity_service.dart';
import 'package:vyom/core/theme/app_theme.dart';
import 'package:vyom/core/widgets/feedback/offline_banner.dart';
import 'package:vyom/features/help/models/support_ticket.dart';
import 'package:vyom/features/help/screens/support_helpdesk_screen.dart';
import 'package:vyom/repositories/nearby_discovery_repository.dart';
import 'package:vyom/repositories/trust_safety_repository.dart';

void main() {
  group('Batch F UI & Performance', () {
    testWidgets(
      'OfflineBanner toggles visibility based on ConnectivityService.isOnline',
      (tester) async {
        ConnectivityService.instance.isOnline.value = true;
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: OfflineBanner())),
        );
        expect(find.textContaining('offline'), findsNothing);

        ConnectivityService.instance.isOnline.value = false;
        await tester.pump();
        expect(find.textContaining('offline'), findsOneWidget);

        ConnectivityService.instance.isOnline.value = true;
        await tester.pump();
        expect(find.textContaining('offline'), findsNothing);
      },
    );

    testWidgets(
      'UI-01: HelpDesk renders cleanly under both lightTheme and darkTheme',
      (tester) async {
        for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: SupportHelpdeskScreen(
                loadTickets: () async => const <SupportTicket>[],
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Support & HelpDesk'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );

    test('P1-11: NearbyDiscoveryRepository validates coordinate bounds before persisting', () async {
      final repo = NearbyDiscoveryRepository(clientProvider: () => null);
      expect(
        await repo.updateDiscoveryLocation(
          userId: 'user-1',
          latitude: 95.0,
          longitude: 77.2,
        ),
        isFalse,
      );
      expect(await repo.fetchSavedDiscoveryLocation(null), isNull);
    });

    test('P1-11: TrustSafetyRepository validates trusted contacts and report inputs', () async {
      final repo = TrustSafetyRepository(
        clientProvider: () => null,
        currentUserIdProvider: () => '00000000-0000-0000-0000-000000000001',
      );
      expect(
        await repo.addTrustedContact(
          name: '',
          phone: '1234567890',
          relationship: 'Friend',
        ),
        isFalse,
      );
      expect(
        await repo.submitUserReport(
          reportedUserId: '00000000-0000-0000-0000-000000000001',
          category: 'spam',
          details: 'self-report must fail',
        ),
        isFalse,
      );
    });
  });
}
