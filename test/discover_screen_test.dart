import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyom/core/widgets/navigation/custom_bottom_nav_bar.dart';
import 'package:vyom/core/widgets/brand/vyom_brand_logo.dart';
import 'package:vyom/features/discover/screens/discover_screen.dart';
import 'package:vyom/features/discover/widgets/discover_feature_artwork.dart';
import 'package:vyom/features/main_shell.dart';
import 'package:vyom/features/soulmatch/widgets/soulmatch_feature_hero.dart';

// 1x1 transparent PNG bytes
final Uint8List _kTransparentImage = Uint8List.fromList(<int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

class _MockHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _FakeHttpClient();
  }
}

class _FakeHttpClient implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #getUrl || invocation.memberName == #openUrl) {
      return Future.value(_FakeHttpClientRequest());
    }
    return null;
  }
}

class _FakeHttpClientRequest implements HttpClientRequest {
  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #close) {
      return Future.value(_FakeHttpClientResponse());
    }
    return null;
  }
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  int get statusCode => 200;

  @override
  int get contentLength => _kTransparentImage.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  HttpHeaders get headers => _FakeHttpHeaders();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_kTransparentImage).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    HttpOverrides.global = _MockHttpOverrides();
  });

  Widget buildDiscoverApp() {
    return const MaterialApp(home: DiscoverScreen());
  }

  group('VYOM Discover Screen Tests', () {
    testWidgets('Renders top app bar with VYOM logo and action icons', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildDiscoverApp());
      await tester.pump(const Duration(milliseconds: 250));

      // Header: drawer menu icon, brand wordmark asset, search + notifications.
      final logo = tester.widget<VyomBrandLogo>(find.byType(VyomBrandLogo));
      expect(logo.wordmarkOnly, isTrue);
      expect(find.text('3'), findsNothing);
      expect(find.byIcon(Icons.menu_rounded), findsOneWidget);
      expect(find.byIcon(Icons.search_rounded), findsOneWidget);
      expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);
    });

    testWidgets('Renders hero section with title and both CTA buttons', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildDiscoverApp());
      await tester.pump(const Duration(milliseconds: 250));

      expect(
        find.textContaining('Discover something', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Explore AI Picks'), findsOneWidget);
      expect(find.text('Watch Tour'), findsOneWidget);
    });

    testWidgets('Renders Quick Explore with all 6 categories', (tester) async {
      tester.view.physicalSize = const Size(412, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildDiscoverApp());
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('People'), findsAtLeastNWidgets(1));
      expect(find.text('Places'), findsAtLeastNWidgets(1));
      expect(find.text('Events'), findsAtLeastNWidgets(1));
      expect(find.text('Community'), findsAtLeastNWidgets(1));
      expect(find.text('Creators'), findsOneWidget);
      expect(find.text('Activities'), findsOneWidget);

      final categoryImages = tester
          .widgetList<Image>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Image &&
                  widget.image is AssetImage &&
                  (widget.image as AssetImage).assetName.contains(
                    '/quick_categories/',
                  ),
            ),
          )
          .toList();
      expect(categoryImages, hasLength(6));
      expect(
        categoryImages.every(
          (image) => image.width == 20 && image.height == 20,
        ),
        isTrue,
      );
    });

    testWidgets('Renders SoulMatch cards with feature artwork', (tester) async {
      tester.view.physicalSize = const Size(412, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildDiscoverApp());
      await tester.pump(const Duration(milliseconds: 250));
      await tester.ensureVisible(find.text('SoulMatch & Compatibility'));
      await tester.pump();

      expect(find.text('SoulMatch & Compatibility'), findsOneWidget);
      expect(find.text('SoulMatch Engine'), findsOneWidget);
      expect(find.byType(DiscoverFeatureArtwork), findsAtLeastNWidgets(1));
      final featureCard = find
          .ancestor(
            of: find.text('SoulMatch Engine'),
            matching: find.byType(GestureDetector),
          )
          .first;
      expect(tester.getSize(featureCard), const Size(176, 188));
      expect(tester.takeException(), isNull);
    });

    testWidgets('SoulMatch feature hero fits a narrow screen', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: SoulMatchFeatureHero(
                icon: Icons.radar_rounded,
                eyebrow: 'COMPATIBILITY INTELLIGENCE',
                title: 'A clearer view of your connection',
                description: 'Compare shared profile signals while keeping private questionnaire answers private.',
                status: 'SIGNAL-BASED',
                signals: ['Personality', 'Interests', 'Shared details'],
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Renders Recommended for You, Places Near You, Upcoming Events, and Trending Communities',
      (tester) async {
        tester.view.physicalSize = const Size(412, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(buildDiscoverApp());
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Recommended for You'), findsOneWidget);
        expect(find.text('Places Near You'), findsOneWidget);
        expect(find.text('Upcoming events'), findsOneWidget);
        expect(find.text('Trending Communities'), findsOneWidget);
        expect(find.textContaining('Ask VYOM AI'), findsOneWidget);
      },
    );

    testWidgets(
      'Places Near You no longer shows a disabled static placeholder',
      (tester) async {
        tester.view.physicalSize = const Size(412, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(buildDiscoverApp());
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Places Near You'), findsOneWidget);
        expect(
          find.text(
            'Search verified nearby venues and build a date plan with Date Planner.',
          ),
          findsNothing,
        );
        expect(find.text('Find nearby places'), findsNothing);
        expect(find.text('The Rosewood Listening Lounge'), findsNothing);
      },
    );

    testWidgets(
      'Shows a retryable empty state when no profiles are available',
      (tester) async {
        tester.view.physicalSize = const Size(412, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(buildDiscoverApp());
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('No profiles loaded yet'), findsOneWidget);
        expect(find.text('Refresh'), findsOneWidget);
      },
    );

    testWidgets('MainShell bottom nav has 6 tabs and excludes Profile', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(home: MainShell(initialIndex: 0)),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byType(CustomBottomNavBar), findsOneWidget);
      expect(find.text('Discover'), findsOneWidget);
      expect(find.text('Explore'), findsOneWidget);
      expect(find.text('Chats'), findsOneWidget);
      expect(find.text('Vyom AI'), findsOneWidget);
      expect(find.text('Community'), findsAtLeastNWidgets(1));
      expect(find.text('Vibe'), findsOneWidget);

      final navBarFinder = find.byType(CustomBottomNavBar);
      expect(
        find.descendant(of: navBarFinder, matching: find.text('Profile')),
        findsNothing,
      );
    });
  });
}
