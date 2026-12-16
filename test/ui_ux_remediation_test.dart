import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/routes/app_routes.dart';
import 'package:vyom/core/theme/app_theme.dart';
import 'package:vyom/features/codex/screens/codex_screen.dart';
import 'package:vyom/features/help/models/support_ticket.dart';
import 'package:vyom/features/help/screens/support_helpdesk_screen.dart';
import 'package:vyom/features/onboarding/screens/step01_account_setup_screen.dart';
import 'package:vyom/features/subscriptions/screens/subscription_tiers_screen.dart';
import 'package:vyom/features/vibe/screens/video_upload_screen.dart';

void main() {
  testWidgets('HelpDesk renders ticket empty state in the current support UI', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: SupportHelpdeskScreen(
          loadTickets: () async => const <SupportTicket>[],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('No tickets yet'),
      400,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Support & HelpDesk'), findsOneWidget);
    expect(find.text('No tickets yet'), findsOneWidget);
    expect(find.text('Create ticket'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HelpDesk ticket form validates before submitting', (
    tester,
  ) async {
    SupportTicketDraft? submittedDraft;
    await tester.pumpWidget(
      MaterialApp(
        home: SupportHelpdeskScreen(
          loadTickets: () async => const <SupportTicket>[],
          createTicket: (draft) async {
            submittedDraft = draft;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create ticket'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit ticket'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a subject between 4 and 140 characters.'),
      findsOneWidget,
    );
    expect(submittedDraft, isNull);

    await tester.scrollUntilVisible(
      find.byType(TextFormField).at(0),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'Login issue');
    await tester.scrollUntilVisible(
      find.byType(TextFormField).at(1),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'I cannot sign in to my account after changing my phone.',
    );
    await tester.tap(find.text('Submit ticket'));
    await tester.pumpAndSettle();
    expect(submittedDraft?.subject, 'Login issue');
    expect(submittedDraft?.category, SupportTicketCategory.general.value);
  });

  testWidgets('HelpDesk searches and filters ticket status', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tickets = [
      SupportTicket(
        id: 'ticket-open',
        category: 'technical',
        accountContext: 'personal',
        ageBand: '18_plus',
        subject: 'Login issue',
        message: 'Cannot sign in after changing my phone.',
        status: 'open',
        priority: 'normal',
        createdAt: DateTime(2026, 12, 10),
        updatedAt: DateTime(2026, 12, 10),
      ),
      SupportTicket(
        id: 'ticket-resolved',
        category: 'creator_account',
        accountContext: 'creator',
        ageBand: '18_plus',
        subject: 'Creator profile update',
        message: 'My profile update is now visible.',
        status: 'resolved',
        priority: 'normal',
        createdAt: DateTime(2026, 12, 9),
        updatedAt: DateTime(2026, 12, 11),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: SupportHelpdeskScreen(loadTickets: () async => tickets),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Login issue'), findsOneWidget);
    expect(find.text('Creator profile update'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Resolved 1'));
    await tester.pumpAndSettle();
    expect(find.text('Login issue'), findsNothing);
    expect(find.text('Creator profile update'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'phone');
    await tester.pumpAndSettle();
    expect(find.text('No tickets match these filters'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('Login issue'), findsOneWidget);
    expect(find.text('Creator profile update'), findsOneWidget);
  });

  testWidgets(
    'Step01AccountSetupScreen Terms & Privacy links open CodexScreen',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          onGenerateRoute: AppRoutes.onGenerateRoute,
          home: const Step01AccountSetupScreen(),
        ),
      );

      await tester.scrollUntilVisible(
        find.text('Terms of Service'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Terms of Service'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(CodexScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Dark theme renders SubscriptionTiersScreen and VideoUploadScreen cleanly',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SubscriptionTiersScreen(),
        ),
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.darkTheme, home: const VideoUploadScreen()),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
