import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/routes/app_routes.dart';
import 'package:vyom/core/routes/route_names.dart';
import 'package:vyom/models/profile_media_item.dart';

void main() {
  testWidgets('media detail route opens the selected profile post', (
    tester,
  ) async {
    AppRoutes.testAuthOverride = true;
    AppRoutes.testAdultEligibilityOverride = true;
    addTearDown(() {
      AppRoutes.testAuthOverride = null;
      AppRoutes.testAdultEligibilityOverride = null;
    });
    const selectedItem = ProfileMediaItem(
      id: 'post-42',
      ownerId: 'user-7',
      ownerName: 'Asha',
      caption: 'The exact post I selected',
      imageUrl: '',
    );

    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: AppRoutes.onGenerateRoute,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.pushNamed(
                context,
                RouteNames.profileMediaDetail,
                arguments: selectedItem,
              ),
              child: const Text('Open post'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open post'));
    await tester.pumpAndSettle();

    expect(find.text('Asha'), findsOneWidget);
    await tester.ensureVisible(find.text('The exact post I selected'));
    expect(find.text('The exact post I selected'), findsOneWidget);
    expect(find.text('This post has no attached image.'), findsOneWidget);
  });
}
