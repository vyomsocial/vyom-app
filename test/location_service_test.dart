import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/location_service.dart';

void main() {
  group('LocationService.coarseCoordinate', () {
    test('rounds coordinates to approximate one-kilometre precision', () {
      expect(LocationService.coarseCoordinate(28.6139, limit: 90), 28.61);
      expect(LocationService.coarseCoordinate(77.2090, limit: 180), 77.21);
    });

    test('rejects non-finite and out-of-range coordinates', () {
      expect(LocationService.coarseCoordinate(double.nan, limit: 90), isNull);
      expect(LocationService.coarseCoordinate(91, limit: 90), isNull);
      expect(LocationService.coarseCoordinate(-181, limit: 180), isNull);
    });
  });
}
