import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/community/screens/circle_detail_screen.dart';

void main() {
  testWidgets(
    'CircleDetailScreen with initialIsJoined=true shows Joined immediately without Join flash',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: CircleDetailScreen(
            communityId: '11111111-1111-4111-8111-111111111111',
            circleName: 'Travelers',
            initialIsJoined: true,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Joined • Leave'), findsOneWidget);
      expect(find.text('Join Circle'), findsNothing);
    },
  );

  testWidgets(
    'CircleDetailScreen with initialRole=admin shows Manage Circle immediately',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: CircleDetailScreen(
            communityId: '11111111-1111-4111-8111-111111111111',
            circleName: 'Founders',
            initialIsJoined: true,
            initialRole: 'admin',
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Manage Circle (Admin)'), findsOneWidget);
      expect(find.text('Join Circle'), findsNothing);
    },
  );
}
