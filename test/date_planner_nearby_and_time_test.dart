import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/date_planner/screens/date_planner_screen.dart';

void main() {
  testWidgets(
    'DatePlannerScreen shows 25 km invite scope and independent Time picker',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: DatePlannerScreen()));
      await tester.pump();

      expect(find.textContaining('25 km'), findsOneWidget);
      expect(find.byIcon(Icons.calendar_month), findsOneWidget);
      expect(find.byIcon(Icons.access_time_rounded), findsOneWidget);

      await tester.ensureVisible(find.byIcon(Icons.access_time_rounded));
      await tester.tap(find.byIcon(Icons.access_time_rounded));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(TimePickerDialog), findsOneWidget);
    },
  );
}
