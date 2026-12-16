import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/services/database_service.dart';

class DatePlace {
  const DatePlace({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.categories,
    this.placeId,
    this.distanceMeters,
    this.openingHours,
    this.website,
  });

  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final List<String> categories;
  final String? placeId;
  final double? distanceMeters;
  final String? openingHours;
  final String? website;

  DatePlace copyWith({double? distanceMeters}) {
    return DatePlace(
      name: name,
      address: address,
      latitude: latitude,
      longitude: longitude,
      categories: categories,
      placeId: placeId,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      openingHours: openingHours,
      website: website,
    );
  }

  factory DatePlace.fromGeoapifyFeature(Map<String, dynamic> feature) {
    final propertiesValue = feature['properties'];
    final properties = propertiesValue is Map<String, dynamic>
        ? propertiesValue
        : <String, dynamic>{};
    final geometryValue = feature['geometry'];
    final geometry = geometryValue is Map<String, dynamic>
        ? geometryValue
        : <String, dynamic>{};
    final coordinates = geometry['coordinates'];
    if (coordinates is! List || coordinates.length < 2) {
      throw const FormatException('Place has no valid coordinates.');
    }

    final longitude = coordinates[0] is num
        ? (coordinates[0] as num).toDouble()
        : null;
    final latitude = coordinates[1] is num
        ? (coordinates[1] as num).toDouble()
        : null;
    final reportedName = properties['name']?.toString().trim() ?? '';
    final addressLine = properties['address_line1']?.toString().trim() ?? '';
    final addressLine2 = properties['address_line2']?.toString().trim() ?? '';
    final formattedAddress = properties['formatted']?.toString().trim() ?? '';
    final name = reportedName.isNotEmpty
        ? reportedName
        : addressLine.isNotEmpty
        ? addressLine
        : formattedAddress.split(',').first.trim();
    if (name.isEmpty ||
        latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw const FormatException('Place is missing required details.');
    }

    final address = formattedAddress.isNotEmpty
        ? formattedAddress
        : (addressLine.isNotEmpty && addressLine != name)
        ? addressLine
        : addressLine2;

    final categories = properties['categories'];
    final rawDistance = properties['distance'];
    final distance = rawDistance is num ? rawDistance.toDouble() : null;
    final rawPlaceId = properties['place_id']?.toString().trim();
    final rawHours = properties['opening_hours']?.toString().trim();
    final rawWebsite = properties['website']?.toString().trim();
    final validWebsite =
        rawWebsite != null &&
            (rawWebsite.startsWith('https://') ||
                rawWebsite.startsWith('http://'))
        ? rawWebsite
        : null;
    return DatePlace(
      name: name,
      address: address,
      latitude: latitude,
      longitude: longitude,
      categories: categories is List
          ? categories.map((category) => category.toString()).toList()
          : const [],
      placeId: rawPlaceId == null || rawPlaceId.isEmpty ? null : rawPlaceId,
      distanceMeters: distance != null && distance >= 0 ? distance : null,
      openingHours: rawHours == null || rawHours.isEmpty ? null : rawHours,
      website: validWebsite,
    );
  }

  static List<DatePlace> parseResponse(Map<String, dynamic> response) {
    final features = response['features'];
    if (features is! List) {
      throw const FormatException('Geoapify response has no places list.');
    }
    final places = <DatePlace>[];
    for (final feature in features.whereType<Map<String, dynamic>>()) {
      try {
        places.add(DatePlace.fromGeoapifyFeature(feature));
      } on FormatException catch (error) {
        debugPrint('Skipping incomplete Geoapify place: $error');
      }
    }
    return places;
  }
}

class GeoapifyPlaceSearchResult {
  const GeoapifyPlaceSearchResult({
    required this.places,
    required this.reachedResultLimit,
  });

  final List<DatePlace> places;
  final bool reachedResultLimit;
}

enum GeoapifyPlaceAction {
  requestPermission,
  openAppSettings,
  openLocationSettings,
}

class GeoapifyPlaceService {
  GeoapifyPlaceService({
    HttpClient? httpClient,
    String? apiKey,
    String? googlePlacesApiKey,
  }) : _httpClient = httpClient ?? HttpClient(),
       _apiKey = (apiKey ?? _configuredApiKey).trim(),
       _googleApiKey = (googlePlacesApiKey ?? _configuredGoogleApiKey).trim();

  static const _configuredApiKey = String.fromEnvironment(
    'GEOAPIFY_API_KEY',
    defaultValue: '3c1815c9f52c4fce93899764340b6cc4',
  );
  static const _configuredGoogleApiKey = String.fromEnvironment(
    'GOOGLE_PLACES_API_KEY',
  );
  static const _radiusMeters = 10000;
  static const _pageSize = 100;
  static const _maxPages = 10;
  static const maxResultsPerSearch = _pageSize * _maxPages;
  static bool get hasGeoapifyKey => _configuredApiKey.isNotEmpty;
  static bool get hasGooglePlacesKey => _configuredGoogleApiKey.isNotEmpty;
  static bool get isConfigured => true;

  static const _categoriesByVibe = [
    'catering.restaurant,catering.cafe,catering.bar',
    'entertainment.museum,entertainment.culture,leisure.park',
    'catering.restaurant,catering.cafe',
  ];

  static const _googleTypesByVibe = [
    ['restaurant', 'cafe', 'bar'],
    ['museum', 'art_gallery', 'park', 'tourist_attraction'],
    ['restaurant', 'cafe', 'bakery'],
  ];

  final HttpClient _httpClient;
  final String _apiKey;
  final String _googleApiKey;

  Future<Position?> _fallbackSavedPosition() async {
    try {
      final saved = await DatabaseService.instance
          .fetchSavedDiscoveryLocation();
      if (saved != null) {
        return Position(
          latitude: saved.latitude,
          longitude: saved.longitude,
          timestamp: DateTime.now(),
          accuracy: 1000,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        );
      }
    } catch (error) {
      debugPrint('Could not read saved discovery location: $error');
    }
    return null;
  }

  Future<Position> currentPosition({bool requestPermission = true}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      final saved = await _fallbackSavedPosition();
      if (saved != null) return saved;
      throw const GeoapifyPlaceException(
        'Turn on device location to find date spots nearby.',
        action: GeoapifyPlaceAction.openLocationSettings,
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.deniedForever) {
      final saved = await _fallbackSavedPosition();
      if (saved != null) return saved;
      throw const GeoapifyPlaceException(
        'Location permission is disabled. Enable it in app settings.',
        action: GeoapifyPlaceAction.openAppSettings,
      );
    }
    if (permission == LocationPermission.denied) {
      if (!requestPermission) {
        final saved = await _fallbackSavedPosition();
        if (saved != null) return saved;
        throw const GeoapifyPlaceException(
          'Allow location access to find places near you.',
          action: GeoapifyPlaceAction.requestPermission,
        );
      }
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      final saved = await _fallbackSavedPosition();
      if (saved != null) return saved;
      throw const GeoapifyPlaceException(
        'Location permission is disabled. Enable it in app settings.',
        action: GeoapifyPlaceAction.openAppSettings,
      );
    }
    if (permission == LocationPermission.denied) {
      final saved = await _fallbackSavedPosition();
      if (saved != null) return saved;
      throw const GeoapifyPlaceException(
        'Location permission is needed to suggest nearby date spots.',
        action: GeoapifyPlaceAction.requestPermission,
      );
    }

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 8),
        ),
      );
      unawaited(
        DatabaseService.instance.updateDiscoveryLocation(
          latitude: pos.latitude,
          longitude: pos.longitude,
        ),
      );
      return pos;
    } catch (error) {
      debugPrint('Could not get live location, checking last known: $error');
      try {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) return lastKnown;
      } catch (fallbackError) {
        debugPrint('Could not get last known location: $fallbackError');
      }
      final saved = await _fallbackSavedPosition();
      if (saved != null) return saved;
      throw const GeoapifyPlaceException(
        'Your current location could not be determined. Try again.',
      );
    }
  }

  Future<GeoapifyPlaceSearchResult> searchNearby({
    required double latitude,
    required double longitude,
    required int vibeIndex,
    int maxResults = maxResultsPerSearch,
  }) async {
    if (vibeIndex < 0 || vibeIndex >= _categoriesByVibe.length) {
      throw ArgumentError.value(vibeIndex, 'vibeIndex');
    }
    if (maxResults < 1 || maxResults > maxResultsPerSearch) {
      throw ArgumentError.value(maxResults, 'maxResults');
    }
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw ArgumentError('Coordinates are outside valid latitude/longitude.');
    }

    if (_apiKey.isEmpty) {
      if (_googleApiKey.isNotEmpty) {
        try {
          final googleResult = await _searchNearbyViaGooglePlaces(
            latitude: latitude,
            longitude: longitude,
            vibeIndex: vibeIndex,
            maxResults: maxResults,
          );
          if (googleResult.places.isNotEmpty) {
            return googleResult;
          }
        } catch (error) {
          debugPrint(
            'Google Places unavailable, falling back (${error.runtimeType}).',
          );
        }
      }
      return _searchNearbyViaOverpass(
        latitude: latitude,
        longitude: longitude,
        vibeIndex: vibeIndex,
        maxResults: maxResults,
      );
    }

    try {
      final placesByKey = <String, DatePlace>{};
      var reachedResultLimit = false;
      final pageCount = (maxResults / _pageSize).ceil();
      for (var page = 0; page < pageCount; page++) {
        final offset = page * _pageSize;
        final pageLimit = (maxResults - offset).clamp(1, _pageSize).toInt();
        final response = await _fetchPage(
          latitude: latitude,
          longitude: longitude,
          categories: _categoriesByVibe[vibeIndex],
          offset: offset,
          limit: pageLimit,
        );
        final features = response['features'];
        if (features is! List) {
          throw const FormatException('Geoapify response has no places list.');
        }

        for (final parsedPlace in DatePlace.parseResponse(response)) {
          final place = parsedPlace.distanceMeters != null
              ? parsedPlace
              : parsedPlace.copyWith(
                  distanceMeters: Geolocator.distanceBetween(
                    latitude,
                    longitude,
                    parsedPlace.latitude,
                    parsedPlace.longitude,
                  ),
                );
          final key =
              place.placeId ??
              '${place.latitude.toStringAsFixed(5)}:'
                  '${place.longitude.toStringAsFixed(5)}:'
                  '${place.name.toLowerCase()}';
          placesByKey.putIfAbsent(key, () => place);
        }

        if (features.length < pageLimit) break;
        if (page == pageCount - 1) reachedResultLimit = true;
      }

      return GeoapifyPlaceSearchResult(
        places: placesByKey.values.toList(),
        reachedResultLimit: reachedResultLimit,
      );
    } on GeoapifyPlaceException {
      rethrow;
    } on TimeoutException {
      throw const GeoapifyPlaceException(
        'Nearby place search timed out. Please try again.',
      );
    } on FormatException catch (error) {
      debugPrint('Geoapify returned invalid place data: $error');
      throw const GeoapifyPlaceException(
        'Nearby places returned invalid data. Please try again.',
      );
    } on SocketException catch (error) {
      debugPrint('Geoapify place search network error: $error');
      throw const GeoapifyPlaceException(
        'Could not connect to nearby place search. Check your internet.',
      );
    } catch (error) {
      debugPrint('Geoapify place search failed (${error.runtimeType}).');
      throw const GeoapifyPlaceException(
        'Nearby places could not be loaded. Please try again.',
      );
    }
  }

  Future<GeoapifyPlaceSearchResult> _searchNearbyViaGooglePlaces({
    required double latitude,
    required double longitude,
    required int vibeIndex,
    required int maxResults,
  }) async {
    final uri = Uri.https('places.googleapis.com', '/v1/places:searchNearby');
    final request = await _httpClient
        .postUrl(uri)
        .timeout(const Duration(seconds: 10));
    request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
    request.headers.set('X-Goog-Api-Key', _googleApiKey);
    request.headers.set(
      'X-Goog-FieldMask',
      'places.id,places.displayName,places.formattedAddress,places.location,places.types,places.regularOpeningHours.weekdayDescriptions,places.websiteUri',
    );
    final payload = jsonEncode({
      'includedTypes': _googleTypesByVibe[vibeIndex],
      'maxResultCount': maxResults.clamp(1, 20),
      'rankPreference': 'DISTANCE',
      'locationRestriction': {
        'circle': {
          'center': {'latitude': latitude, 'longitude': longitude},
          'radius': _radiusMeters.toDouble(),
        },
      },
    });
    request.add(utf8.encode(payload));
    final response = await request.close().timeout(const Duration(seconds: 15));
    final body = await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      debugPrint('Google Places request failed: HTTP ${response.statusCode}.');
      throw GeoapifyPlaceException(
        'Nearby place search failed (HTTP ${response.statusCode}).',
      );
    }
    final decoded = jsonDecode(body);
    final rawPlaces = decoded is Map ? decoded['places'] : null;
    if (rawPlaces is! List) {
      return const GeoapifyPlaceSearchResult(
        places: [],
        reachedResultLimit: false,
      );
    }
    final places = <DatePlace>[];
    for (final raw in rawPlaces.whereType<Map>()) {
      final displayName = raw['displayName'] is Map
          ? (raw['displayName']['text']?.toString().trim() ?? '')
          : '';
      final loc = raw['location'] is Map ? raw['location'] as Map : null;
      final lat = (loc?['latitude'] as num?)?.toDouble();
      final lng = (loc?['longitude'] as num?)?.toDouble();
      if (displayName.isEmpty || lat == null || lng == null) continue;
      final types = raw['types'] is List
          ? (raw['types'] as List).map((e) => e.toString()).toList()
          : const <String>[];
      final weekdayDesc =
          raw['regularOpeningHours'] is Map &&
              raw['regularOpeningHours']['weekdayDescriptions'] is List
          ? (raw['regularOpeningHours']['weekdayDescriptions'] as List)
                .map((e) => e.toString())
                .join(' · ')
          : null;
      final website = raw['websiteUri']?.toString().trim();
      places.add(
        DatePlace(
          name: displayName,
          address: raw['formattedAddress']?.toString().trim() ?? '',
          latitude: lat,
          longitude: lng,
          categories: types,
          placeId: raw['id']?.toString().trim(),
          distanceMeters: Geolocator.distanceBetween(
            latitude,
            longitude,
            lat,
            lng,
          ),
          openingHours: weekdayDesc?.isNotEmpty == true ? weekdayDesc : null,
          website: website?.isNotEmpty == true ? website : null,
        ),
      );
    }
    places.sort(
      (a, b) => (a.distanceMeters ?? double.infinity).compareTo(
        b.distanceMeters ?? double.infinity,
      ),
    );
    return GeoapifyPlaceSearchResult(places: places, reachedResultLimit: false);
  }

  @visibleForTesting
  static String buildOverpassQuery({
    required double latitude,
    required double longitude,
    required int vibeIndex,
    required int limit,
  }) {
    final around = '(around:8000,$latitude,$longitude)';
    final filter = switch (vibeIndex) {
      0 => 'nwr["amenity"~"restaurant|cafe|bar|pub"]$around;',
      1 =>
        'nwr["tourism"~"museum|gallery|attraction"]$around;'
            'nwr["leisure"~"park|garden"]$around;',
      _ => 'nwr["amenity"~"restaurant|cafe|fast_food"]$around;',
    };
    return '[out:json][timeout:10];($filter);out center $limit;';
  }

  Future<GeoapifyPlaceSearchResult> _searchNearbyViaOverpass({
    required double latitude,
    required double longitude,
    required int vibeIndex,
    required int maxResults,
  }) async {
    final limit = maxResults.clamp(1, 50);
    final query = buildOverpassQuery(
      latitude: latitude,
      longitude: longitude,
      vibeIndex: vibeIndex,
      limit: limit,
    );

    final endpoints = [
      Uri.https('overpass-api.de', '/api/interpreter'),
      Uri.https('overpass.kumi.systems', '/api/interpreter'),
    ];

    for (final uri in endpoints) {
      try {
        final request = await _httpClient
            .postUrl(uri)
            .timeout(const Duration(seconds: 8));
        request.headers.set(HttpHeaders.userAgentHeader, 'VYOM-App/1.0');
        request.headers.set(
          HttpHeaders.contentTypeHeader,
          'application/x-www-form-urlencoded; charset=utf-8',
        );
        request.add(utf8.encode('data=${Uri.encodeQueryComponent(query)}'));
        final response = await request.close().timeout(
          const Duration(seconds: 12),
        );
        final body = await response
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 12));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          continue;
        }
        final decoded = jsonDecode(body);
        final elements = decoded is Map ? decoded['elements'] : null;
        if (elements is! List) continue;

        final places = <DatePlace>[];
        for (final raw in elements.whereType<Map>()) {
          final tags = raw['tags'] is Map
              ? Map<String, dynamic>.from(raw['tags'] as Map)
              : <String, dynamic>{};
          final name = tags['name']?.toString().trim() ?? '';
          final center = raw['center'] is Map ? raw['center'] as Map : null;
          final lat = ((raw['lat'] ?? center?['lat']) as num?)?.toDouble();
          final lon = ((raw['lon'] ?? center?['lon']) as num?)?.toDouble();
          if (name.isEmpty || lat == null || lon == null) continue;
          final addrParts = [
            tags['addr:housenumber']?.toString().trim() ?? '',
            tags['addr:street']?.toString().trim() ?? '',
            tags['addr:suburb']?.toString().trim() ?? '',
            tags['addr:city']?.toString().trim() ?? '',
          ].where((p) => p.isNotEmpty).toList();
          final cat =
              tags['amenity']?.toString() ??
              tags['tourism']?.toString() ??
              tags['leisure']?.toString() ??
              'venue';
          final rawWebsite = tags['website']?.toString().trim();
          final validWebsite =
              rawWebsite != null &&
                  (rawWebsite.startsWith('https://') ||
                      rawWebsite.startsWith('http://'))
              ? rawWebsite
              : null;
          places.add(
            DatePlace(
              name: name,
              address: addrParts.join(', '),
              latitude: lat,
              longitude: lon,
              categories: [cat],
              placeId: 'osm_${raw['id']}',
              distanceMeters: Geolocator.distanceBetween(
                latitude,
                longitude,
                lat,
                lon,
              ),
              openingHours: tags['opening_hours']?.toString().trim(),
              website: validWebsite,
            ),
          );
        }
        if (places.isNotEmpty) {
          places.sort(
            (a, b) => (a.distanceMeters ?? double.infinity).compareTo(
              b.distanceMeters ?? double.infinity,
            ),
          );
          return GeoapifyPlaceSearchResult(
            places: places,
            reachedResultLimit: false,
          );
        }
      } catch (error) {
        debugPrint('Overpass endpoint $uri failed: $error');
      }
    }

    // Secondary free fallback via Photon (Komoot OpenStreetMap search)
    try {
      final qTerm = switch (vibeIndex) {
        1 => 'park',
        2 => 'restaurant',
        _ => 'cafe',
      };
      final uri = Uri.https('photon.komoot.io', '/api/', {
        'q': qTerm,
        'lat': latitude.toStringAsFixed(5),
        'lon': longitude.toStringAsFixed(5),
        'limit': '${maxResults.clamp(1, 20)}',
      });
      final request = await _httpClient
          .getUrl(uri)
          .timeout(const Duration(seconds: 8));
      request.headers.set(HttpHeaders.userAgentHeader, 'VYOM-App/1.0');
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = await response.transform(utf8.decoder).join();
        final decoded = jsonDecode(body);
        final features = decoded is Map ? decoded['features'] : null;
        if (features is List) {
          final places = <DatePlace>[];
          for (final f in features.whereType<Map>()) {
            final props = f['properties'] is Map
                ? f['properties'] as Map
                : const {};
            final geom = f['geometry'] is Map ? f['geometry'] as Map : const {};
            final coords = geom['coordinates'] is List
                ? geom['coordinates'] as List
                : const [];
            if (coords.length < 2) continue;
            final lon = (coords[0] as num?)?.toDouble();
            final lat = (coords[1] as num?)?.toDouble();
            final name = props['name']?.toString().trim() ?? '';
            if (name.isEmpty || lat == null || lon == null) continue;
            final addrParts = [
              props['street']?.toString().trim() ?? '',
              props['district']?.toString().trim() ?? '',
              props['city']?.toString().trim() ?? '',
            ].where((s) => s.isNotEmpty).toList();
            places.add(
              DatePlace(
                name: name,
                address: addrParts.join(', '),
                latitude: lat,
                longitude: lon,
                categories: [props['osm_value']?.toString() ?? qTerm],
                placeId: 'photon_${props['osm_id'] ?? name}',
                distanceMeters: Geolocator.distanceBetween(
                  latitude,
                  longitude,
                  lat,
                  lon,
                ),
              ),
            );
          }
          places.sort(
            (a, b) => (a.distanceMeters ?? double.infinity).compareTo(
              b.distanceMeters ?? double.infinity,
            ),
          );
          if (places.isNotEmpty) {
            return GeoapifyPlaceSearchResult(
              places: places,
              reachedResultLimit: false,
            );
          }
        }
      }
    } catch (error) {
      debugPrint('Photon fallback failed: $error');
    }

    throw const GeoapifyPlaceException(
      'Nearby places could not be loaded. Please try again.',
    );
  }

  Future<Map<String, dynamic>> _fetchPage({
    required double latitude,
    required double longitude,
    required String categories,
    required int offset,
    required int limit,
  }) async {
    final uri = Uri.https('api.geoapify.com', '/v2/places', {
      'categories': categories,
      'filter': 'circle:$longitude,$latitude,$_radiusMeters',
      'bias': 'proximity:$longitude,$latitude',
      'limit': '$limit',
      'offset': '$offset',
      'apiKey': _apiKey,
    });

    final request = await _httpClient
        .getUrl(uri)
        .timeout(const Duration(seconds: 10));
    final response = await request.close().timeout(const Duration(seconds: 15));
    final body = await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      debugPrint('Geoapify place search failed: HTTP ${response.statusCode}.');
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const GeoapifyPlaceException(
          'Geoapify rejected the API key. Check your local Geoapify config.',
        );
      }
      if (response.statusCode == 429) {
        throw const GeoapifyPlaceException(
          'Nearby place search is temporarily rate-limited. Try again later.',
        );
      }
      throw const GeoapifyPlaceException(
        'Nearby places could not be loaded. Please try again.',
      );
    }

    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected Geoapify response.');
    }
    return decoded;
  }

  void close() {
    _httpClient.close(force: true);
  }
}

class GeoapifyPlaceException implements Exception {
  const GeoapifyPlaceException(this.message, {this.action});

  final String message;
  final GeoapifyPlaceAction? action;

  @override
  String toString() => message;
}
