import 'package:flutter_test/flutter_test.dart';
import 'package:onedistrict/features/location/config/geo_settings.dart';
import 'package:onedistrict/features/location/constants/map_constants.dart';
import 'package:onedistrict/features/location/utils/nearby.dart';

void main() {
  group('Nearby.namedPoint', () {
    test('resolves an exact town name', () {
      expect(Nearby.namedPoint(['Balrampur']).latitude,
          MapConstants.cityCenters['Balrampur']!.latitude);
    });

    test('resolves a town embedded in a larger address', () {
      expect(Nearby.namedPoint(['Civil Lines, Balrampur']).latitude,
          MapConstants.cityCenters['Balrampur']!.latitude);
    });

    test('is case-insensitive and trims', () {
      expect(Nearby.namedPoint(['  balrampur ']).latitude,
          MapConstants.cityCenters['Balrampur']!.latitude);
    });

    test('falls through blank entries to the first known name', () {
      expect(Nearby.namedPoint([null, '', 'Tulsipur']).latitude,
          MapConstants.cityCenters['Tulsipur']!.latitude);
    });

    test('falls back to the district centre when nothing matches', () {
      expect(Nearby.namedPoint(['Some Unknown Village']).latitude,
          MapConstants.districtCenter.latitude);
    });
  });

  group('event nearby radius', () {
    test('a Balrampur venue is within the event radius of Balrampur', () {
      final venue = Nearby.namedPoint(['Civil Lines, Balrampur']);
      final origin = MapConstants.cityCenters['Balrampur']!;
      final d = Nearby.distanceKm(
        origin.latitude,
        origin.longitude,
        venue.latitude,
        venue.longitude,
      );
      expect(d, lessThanOrEqualTo(GeoSettings.defaultRadiusForEvent));
    });
  });
}
