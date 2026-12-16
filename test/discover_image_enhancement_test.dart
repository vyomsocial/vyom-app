import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/constants/asset_constants.dart';
import 'package:vyom/features/discover/models/discover_event_model.dart';
import 'package:vyom/features/discover/widgets/discover_feature_artwork.dart';
import 'package:vyom/features/discover/widgets/upcoming_events_section.dart';

void main() {
  group('Discover premium image enhancements', () {
    testWidgets(
      'SoulMatch Engine and Synastry Heatmap use generated cosmic assets',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  SizedBox(
                    width: 174,
                    height: 84,
                    child: DiscoverFeatureArtwork(
                      featureTitle: 'SoulMatch Engine',
                      isDark: false,
                    ),
                  ),
                  SizedBox(
                    width: 174,
                    height: 84,
                    child: DiscoverFeatureArtwork(
                      featureTitle: 'Synastry Heatmap',
                      isDark: false,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        final images = tester.widgetList<Image>(find.byType(Image)).toList();
        expect(images.length, 2);
        String assetNameOf(Image img) {
          final provider = img.image;
          if (provider is ResizeImage) {
            return (provider.imageProvider as AssetImage).assetName;
          }
          return (provider as AssetImage).assetName;
        }

        expect(assetNameOf(images[0]), AssetConstants.soulmatchEngine);
        expect(assetNameOf(images[1]), AssetConstants.synastryHeatmap);
      },
    );

    testWidgets(
      'UpcomingEventsSection preserves empty state when no real events exist',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: UpcomingEventsSection(events: <DiscoverEventModel>[]),
            ),
          ),
        );
        await tester.pump();

        expect(
          find.text(
            'No upcoming events yet. Check back soon for new community plans.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
