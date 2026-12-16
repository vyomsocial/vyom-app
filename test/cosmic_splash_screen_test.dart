import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/routes/route_names.dart';
import 'package:vyom/features/auth/screens/splash_screen.dart';

void main() {
  testWidgets('Splash uses bundled galaxy and supplied VYOM logo assets', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        routes: {
          RouteNames.welcome: (_) => const Scaffold(body: Text('WelcomeRoute')),
        },
        home: const SplashScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    final galaxyBytes = await rootBundle.load(
      'assets/images/vyom_splash_milky_way.jpg',
    );
    expect(galaxyBytes.lengthInBytes, greaterThan(0));
    expect(
      find.byKey(const ValueKey('splash-galaxy-background')),
      findsOneWidget,
    );

    final assetNames = tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => image.image)
        .whereType<AssetImage>()
        .map((image) => image.assetName)
        .toList();
    expect(assetNames, contains('assets/logos/vyom_logo.png'));
    expect(find.text('Your universe. Your connections.'), findsOneWidget);
    expect(find.text('Connect • Share • Belong'), findsNothing);

    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets(
    'Splash layout is overflow-free across phone sizes and text scales',
    (tester) async {
      const viewports = [
        Size(320, 568), // Small Android phone
        Size(390, 844), // Standard Android phone
        Size(430, 932), // Large Android phone
      ];

      for (final size in viewports) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: size,
              padding: const EdgeInsets.only(top: 44, bottom: 24),
              textScaler: const TextScaler.linear(1.5),
            ),
            child: MaterialApp(
              routes: {
                RouteNames.welcome: (_) =>
                    const Scaffold(body: Text('WelcomeRoute')),
              },
              home: const SplashScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));
        expect(
          tester.takeException(),
          isNull,
          reason: 'Splash should render without overflow at $size',
        );
        await tester.pump(const Duration(milliseconds: 400));
      }
      addTearDown(tester.view.resetPhysicalSize);
    },
  );

  testWidgets(
    'Splash routes unauthenticated users to Welcome after its entrance',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          routes: {
            RouteNames.welcome: (_) =>
                const Scaffold(body: Text('WelcomeRoute')),
          },
          home: const SplashScreen(),
        ),
      );
      expect(find.text('Your universe. Your connections.'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 950));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('WelcomeRoute'), findsOneWidget);
    },
  );
}
