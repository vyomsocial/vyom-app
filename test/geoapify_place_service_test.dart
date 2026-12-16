import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/date_planner/services/geoapify_place_service.dart';

void main() {
  group('GeoapifyPlaceService', () {
    test('buildOverpassQuery applies around filter to every union branch', () {
      final queryVibe1 = GeoapifyPlaceService.buildOverpassQuery(
        latitude: 19.076,
        longitude: 72.8777,
        vibeIndex: 1,
        limit: 40,
      );
      expect(
        queryVibe1,
        contains(
          'nwr["tourism"~"museum|gallery|attraction"](around:8000,19.076,72.8777);',
        ),
      );
      expect(
        queryVibe1,
        contains('nwr["leisure"~"park|garden"](around:8000,19.076,72.8777);'),
      );
    });

    test('DatePlace.parseResponse parses valid Geoapify features', () {
      final places = DatePlace.parseResponse({
        'features': [
          {
            'properties': {
              'name': 'Blue Tokai Coffee',
              'formatted': 'Bandra West, Mumbai',
              'categories': ['catering.cafe'],
              'place_id': 'p1',
              'distance': 450,
            },
            'geometry': {
              'coordinates': [72.83, 19.06],
            },
          },
        ],
      });
      expect(places, hasLength(1));
      expect(places.first.name, 'Blue Tokai Coffee');
      expect(places.first.distanceMeters, 450);
    });
  });
}
