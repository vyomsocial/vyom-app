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
    await tester.pump(const Duration(milliseconds: 900));

    final galaxyBytes = await rootBundle.load(
      'assets/images/vyom_splash_milky_way.jpg',
    );
    expect(galaxyBytes.lengthInBytes, greaterThan(0));
    expect(
      find.byKey(const ValueKey('splash-galaxy-background')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('splash-orbital-ring')),
      findsOneWidget,
    );

    final logoFinder = find.byKey(const ValueKey('splash-vyom-logo'));
    expect(logoFinder, findsOneWidget);
    final logoWidget = tester.widget<Image>(logoFinder);
    expect(
      (logoWidget.image as AssetImage).assetName,
      'assets/logos/vyom_logo.png',
    );
    expect(logoWidget.fit, BoxFit.contain);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, const Color(0xFFFFFFFF));

    // Verify logo is horizontally centered in the viewport
    final screenCenter = tester.getCenter(find.byType(SplashScreen));
    final logoCenter = tester.getCenter(logoFinder);
    expect((logoCenter.dx - screenCenter.dx).abs(), lessThan(1.0));

    expect(find.text('Your universe. Your connections.'), findsOneWidget);
    expect(find.text('Connect • Share • Belong'), findsNothing);

    await tester.pump(const Duration(milliseconds: 950));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Splash layout is overflow-free across phone sizes and text scales',
    (tester) async {
      const viewports = [
        Size(320, 568), // Small Android phone
        Size(390, 844), // Standard Android phone
        Size(430, 932), // Large Android phone
        Size(844, 390), // Landscape Android phone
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

      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pumpAndSettle();
      expect(find.text('WelcomeRoute'), findsOneWidget);
    },
  );

  testWidgets(
    'Splash respects reduced motion and routes cleanly without hanging',
    (tester) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            routes: {
              RouteNames.welcome: (_) =>
                  const Scaffold(body: Text('WelcomeRoute')),
            },
            home: const SplashScreen(),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('splash-vyom-logo')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.text('WelcomeRoute'), findsOneWidget);
    },
  );
}
