import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/date_planner/services/geoapify_place_service.dart';

void main() {
  test('Geoapify places are parsed into usable venue details', () {
    final places = DatePlace.parseResponse({
      'features': [
        {
          'properties': {
            'name': 'Cafe Example',
            'formatted': '10 Main Street, Example City',
            'categories': ['catering.cafe'],
            'distance': 450,
          },
          'geometry': {
            'coordinates': [77.21, 28.61],
          },
        },
      ],
    });

    expect(places, hasLength(1));
    expect(places.single.name, 'Cafe Example');
    expect(places.single.address, '10 Main Street, Example City');
    expect(places.single.latitude, 28.61);
    expect(places.single.longitude, 77.21);
    expect(places.single.distanceMeters, 450);
    expect(places.single.categories, ['catering.cafe']);
  });

  test('incomplete Geoapify features do not hide valid nearby places', () {
    final places = DatePlace.parseResponse({
      'features': [
        {
          'properties': {'name': 'Incomplete place'},
          'geometry': {'coordinates': []},
        },
        {
          'properties': {'name': 'Cafe Example'},
          'geometry': {
            'coordinates': [77.21, 28.61],
          },
        },
      ],
    });

    expect(places, hasLength(1));
    expect(places.single.name, 'Cafe Example');
  });

  test(
    'address-only features remain usable and invalid coordinates are skipped',
    () {
      final places = DatePlace.parseResponse({
        'features': [
          {
            'properties': {
              'address_line1': '12 Main Street',
              'formatted': '12 Main Street, Example City',
              'place_id': 'place-address-only',
            },
            'geometry': {
              'coordinates': [77.21, 28.61],
            },
          },
          {
            'properties': {'name': 'Invalid coordinates'},
            'geometry': {
              'coordinates': ['77.21', 28.61],
            },
          },
        ],
      });

      expect(places, hasLength(1));
      expect(places.single.name, '12 Main Street');
      expect(places.single.placeId, 'place-address-only');
    },
  );

  test('nearby search paginates and deduplicates Geoapify place IDs', () async {
    final firstPage = List.generate(100, _feature);
    final client = _FakeGeoapifyHttpClient({
      0: {'features': firstPage},
      100: {
        'features': [_feature(99), _feature(100)],
      },
    });
    final service = GeoapifyPlaceService(
      httpClient: client,
      apiKey: 'test-key',
    );

    try {
      final result = await service.searchNearby(
        latitude: 28.61,
        longitude: 77.21,
        vibeIndex: 1,
      );

      expect(result.places, hasLength(101));
      expect(result.reachedResultLimit, isFalse);
      expect(client.requestedUris.map((uri) => uri.queryParameters['offset']), [
        '0',
        '100',
      ]);
      expect(
        client.requestedUris.first.queryParameters['filter'],
        'circle:77.21,28.61,10000',
      );
      expect(
        client.requestedUris.first.queryParameters['categories'],
        'entertainment.museum,entertainment.culture,leisure.park',
      );
    } finally {
      service.close();
    }
  });

  test('nearby preview can request a smaller result set', () async {
    const previewLimit = 12;
    final client = _FakeGeoapifyHttpClient({
      0: {'features': List.generate(previewLimit, _feature)},
    });
    final service = GeoapifyPlaceService(
      httpClient: client,
      apiKey: 'test-key',
    );

    try {
      final result = await service.searchNearby(
        latitude: 28.61,
        longitude: 77.21,
        vibeIndex: 0,
        maxResults: previewLimit,
      );

      expect(result.places, hasLength(previewLimit));
      expect(result.reachedResultLimit, isTrue);
      expect(client.requestedUris, hasLength(1));
      expect(
        client.requestedUris.single.queryParameters['limit'],
        '$previewLimit',
      );
    } finally {
      service.close();
    }
  });

  test(
    'nearby search stops at its result limit and reports partial results',
    () async {
      final pages = <int, Map<String, dynamic>>{};
      for (var page = 0; page < 10; page++) {
        pages[page * 100] = {
          'features': List.generate(
            100,
            (index) => _feature(page * 100 + index),
          ),
        };
      }
      final client = _FakeGeoapifyHttpClient(pages);
      final service = GeoapifyPlaceService(
        httpClient: client,
        apiKey: 'test-key',
      );

      try {
        final result = await service.searchNearby(
          latitude: 28.61,
          longitude: 77.21,
          vibeIndex: 0,
        );

        expect(
          result.places,
          hasLength(GeoapifyPlaceService.maxResultsPerSearch),
        );
        expect(result.reachedResultLimit, isTrue);
        expect(client.requestedUris, hasLength(10));
      } finally {
        service.close();
      }
    },
  );

  test(
    'computes distance fallback and parses opening hours and valid website',
    () async {
      final client = _FakeGeoapifyHttpClient({
        0: {
          'features': [
            {
              'properties': {
                'name': 'Velvet Bistro',
                'address_line1': 'Velvet Bistro',
                'address_line2': 'Connaught Place, New Delhi',
                'opening_hours': 'Mo-Su 11:00-23:00',
                'website': 'https://velvetbistro.example.com',
                'place_id': 'velvet-1',
              },
              'geometry': {
                'coordinates': [77.22, 28.62],
              },
            },
          ],
        },
      });
      final service = GeoapifyPlaceService(
        httpClient: client,
        apiKey: 'test-key',
      );

      try {
        final result = await service.searchNearby(
          latitude: 28.61,
          longitude: 77.21,
          vibeIndex: 0,
          maxResults: 10,
        );

        expect(result.places, hasLength(1));
        final place = result.places.single;
        expect(place.name, 'Velvet Bistro');
        expect(place.address, 'Connaught Place, New Delhi');
        expect(place.openingHours, 'Mo-Su 11:00-23:00');
        expect(place.website, 'https://velvetbistro.example.com');
        expect(place.distanceMeters, isNotNull);
        expect(place.distanceMeters!, greaterThan(500));
      } finally {
        service.close();
      }
    },
  );

  test('hasGooglePlacesKey is false without compile-time key and API errors fail safely', () async {
    expect(GeoapifyPlaceService.hasGooglePlacesKey, isFalse);
    final client = _FakeGeoapifyHttpClient(
      {},
      statusCode: HttpStatus.unauthorized,
    );
    final service = GeoapifyPlaceService(
      httpClient: client,
      apiKey: 'test-invalid-key',
      googlePlacesApiKey: '',
    );

    try {
      await expectLater(
        service.searchNearby(latitude: 28.61, longitude: 77.21, vibeIndex: 0),
        throwsA(isA<GeoapifyPlaceException>()),
      );
    } finally {
      service.close();
    }
  });
}

Map<String, dynamic> _feature(int index) => {
  'properties': {
    'name': 'Cafe $index',
    'formatted': '$index Main Street, Example City',
    'categories': ['catering.cafe'],
    'distance': index.toDouble(),
    'place_id': 'place-$index',
  },
  'geometry': {
    'coordinates': [77.21 + index / 100000, 28.61],
  },
};

class _FakeGeoapifyHttpClient implements HttpClient {
  _FakeGeoapifyHttpClient(this.pages, {this.statusCode = HttpStatus.ok});

  final Map<int, Map<String, dynamic>> pages;
  final int statusCode;
  final requestedUris = <Uri>[];

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requestedUris.add(url);
    final offset = int.tryParse(url.queryParameters['offset'] ?? '') ?? 0;
    final body = jsonEncode(pages[offset] ?? {'features': []});
    return _FakeGeoapifyHttpClientRequest(
      _FakeGeoapifyHttpClientResponse(
        utf8.encode(body),
        statusCode: statusCode,
      ),
    );
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGeoapifyHttpClientRequest implements HttpClientRequest {
  _FakeGeoapifyHttpClientRequest(this.response);

  final HttpClientResponse response;

  @override
  final HttpHeaders headers = _FakeGeoapifyHttpHeaders();

  @override
  Future<HttpClientResponse> close() async => response;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGeoapifyHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeGeoapifyHttpClientResponse(this.body, {this.statusCode = HttpStatus.ok});

  final List<int> body;

  @override
  final int statusCode;

  @override
  int get contentLength => body.length;

  @override
  HttpHeaders get headers => _FakeGeoapifyHttpHeaders();

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(body).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGeoapifyHttpHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
