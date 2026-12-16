import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/help/models/support_ticket.dart';

void main() {
  group('Support HelpDesk model', () {
    test(
      'under-18 drafts are fast-tracked regardless of selected category',
      () {
        const draft = SupportTicketDraft(
          category: 'general',
          accountContext: 'personal',
          ageBand: 'under_18',
          subject: 'Need help signing in',
          message: 'I cannot access my account after changing my phone.',
        );

        expect(draft.requiresFastTrack, isTrue);
      },
    );

    test(
      'child-safety drafts are fast-tracked even when age is undisclosed',
      () {
        const draft = SupportTicketDraft(
          category: 'child_safety',
          accountContext: 'not_applicable',
          ageBand: 'prefer_not_to_say',
          subject: 'Safety concern',
          message: 'I need help reporting a safety concern.',
        );

        expect(draft.requiresFastTrack, isTrue);
      },
    );

    test('ordinary adult drafts are not fast-tracked', () {
      const draft = SupportTicketDraft(
        category: 'technical',
        accountContext: 'personal',
        ageBand: '18_plus',
        subject: 'Profile will not load',
        message: 'My profile page stays blank after I sign in.',
      );

      expect(draft.requiresFastTrack, isFalse);
    });
  });
}
