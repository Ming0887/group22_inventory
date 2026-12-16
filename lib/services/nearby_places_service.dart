import 'dart:async';
import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';
import '../models/nearby_place.dart';

/// Raised when every public Overpass mirror is unreachable or answers with a
/// payload that is not JSON.
///
/// Public mirrors reply to outages and rate limiting with an HTML/XML page and
/// a `200` status, so a status-code check alone is not enough; the previous
/// implementation handed that page to `jsonDecode` and surfaced a raw
/// `FormatException` on the Nearby screen.
class NearbyPlacesException implements Exception {
  const NearbyPlacesException(this.message, {this.detail});

  /// Text that is safe to show to the user.
  final String message;

  /// Technical cause(s), for logs only.
  final String? detail;

  @override
  String toString() => detail == null ? message : '$message ($detail)';
}

/// Reads places near the user.
///
/// Preferred source: the admin-managed `public.facilities` table (name, address,
/// latitude, longitude), so a store added from the web admin appears in the app.
/// Fallback source: REAL OpenStreetMap shop features via the public Overpass API.
/// Many OSM entries are ordinary shops; we do NOT assert they are wholesalers.
/// Public Overpass can be slow or rate limited; production needs a contract.
class NearbyPlacesService {
  final http.Client _client;
  final bool? _useFacilitiesOverride;
  static const radiusMeters = 5000;
  static const _maxPlaces = 40;

  /// [client] is injectable so tests can simulate an outage page without a
  /// real network call.
  NearbyPlacesService({bool? useFacilitiesTable, http.Client? client})
    : _useFacilitiesOverride = useFacilitiesTable,
      _client = client ?? http.Client();

  /// Only meaningful when Supabase is configured; a caller (or test) can force
  /// either source explicitly.
  bool get _usesFacilities => _useFacilitiesOverride ?? AppConfig.usesSupabase;

  Future<List<NearbyPlace>> find(double latitude, double longitude) async {
    // Managed facilities are authoritative when they exist. They are only a
    // preference: an empty table or a failed request falls back to Overpass so
    // the screen never goes blank because the admin list is still empty.
    if (_usesFacilities) {
      final managed = await _fromFacilities(latitude, longitude);
      if (managed.isNotEmpty) return managed;
    }
    return _fromOverpass(latitude, longitude);
  }

  Future<List<NearbyPlace>> _fromFacilities(
    double latitude,
    double longitude,
  ) async {
    try {
      final rows = await Supabase.instance.client
          .from('facilities')
          .select('id, name, address, latitude, longitude')
          .limit(200);
      final places = <NearbyPlace>[];
      for (final raw in rows as List<dynamic>) {
        if (raw is! Map) continue;
        final name = (raw['name']?.toString() ?? '').trim();
        if (name.isEmpty) continue;
        final lat = _toDouble(raw['latitude']);
        final lon = _toDouble(raw['longitude']);
        if (lat == null || lon == null) continue;
        final distance = Geolocator.distanceBetween(
          latitude,
          longitude,
          lat,
          lon,
        );
        if (distance > radiusMeters) continue;
        places.add(
          NearbyPlace(
            id: 'facility/${raw['id'] ?? '$lat,$lon'}',
            name: name,
            type: 'Managed place',
            latitude: lat,
            longitude: lon,
            distanceMeters: distance,
            address: (raw['address']?.toString() ?? '').trim(),
          ),
        );
      }
      return _ranked(places);
    } catch (_) {
      // Missing configuration, RLS rejection or a network error: leave it to
      // the Overpass fallback instead of surfacing an error to the screen.
      return const <NearbyPlace>[];
    }
  }

  Future<List<NearbyPlace>> _fromOverpass(
    double latitude,
    double longitude,
  ) async {
    final query =
        '''
[out:json][timeout:25];
(
  nwr["shop"~"^(supermarket|convenience|wholesale|greengrocer)\$"](around:$radiusMeters,$latitude,$longitude);
);
out center tags;
''';
    // Public mirrors rate-limit and go down regularly. Try several, and only
    // accept a reply that really is JSON: an outage or rate-limit page comes
    // back as HTML/XML with a 200 status.
    Map<String, dynamic>? decoded;
    final failures = <String>[];
    for (final endpoint in [
      'https://overpass-api.de/api/interpreter',
      'https://overpass.kumi.systems/api/interpreter',
      'https://overpass.private.coffee/api/interpreter',
      'https://lz4.overpass-api.de/api/interpreter',
    ]) {
      try {
        final candidate = await _client
            .post(
              Uri.parse(endpoint),
              headers: {
                'Accept': 'application/json',
                'User-Agent':
                    'SmartStockStudentApp/1.0 (educational demonstration)',
              },
              body: {'data': query},
            )
            .timeout(const Duration(seconds: 20));
        if (candidate.statusCode != 200) {
          failures.add('HTTP ${candidate.statusCode}');
          continue;
        }
        final contentType = (candidate.headers['content-type'] ?? '')
            .toLowerCase();
        final body = candidate.body.trimLeft();
        if (!contentType.contains('json') || !body.startsWith('{')) {
          failures.add('non-JSON reply');
          continue;
        }
        final parsed = jsonDecode(candidate.body);
        if (parsed is Map<String, dynamic>) {
          decoded = parsed;
          break;
        }
        failures.add('unexpected JSON shape');
      } catch (e) {
        failures.add(_shortError(e));
      }
    }
    if (decoded == null) {
      throw NearbyPlacesException(
        'Live store data is unavailable right now. Check your internet '
        'connection and tap Try again.',
        detail: failures.isEmpty ? null : failures.join('; '),
      );
    }
    final elements = (decoded['elements'] as List<dynamic>? ?? []);
    final places = <NearbyPlace>[];
    for (final raw in elements) {
      if (raw is! Map<String, dynamic>) continue;
      final tags = (raw['tags'] as Map<String, dynamic>?) ?? {};
      final name = (tags['name'] as String? ?? '').trim();
      if (name.isEmpty) continue;
      final center = raw['center'] as Map<String, dynamic>?;
      final latValue = raw['lat'] ?? center?['lat'];
      final lonValue = raw['lon'] ?? center?['lon'];
      if (latValue is! num || lonValue is! num) continue;
      final lat = latValue.toDouble();
      final lon = lonValue.toDouble();
      final distance = Geolocator.distanceBetween(
        latitude,
        longitude,
        lat,
        lon,
      );
      if (distance > radiusMeters) continue;
      final addressParts = [
        tags['addr:street'],
        tags['addr:city'],
      ].whereType<String>().where((value) => value.trim().isNotEmpty);
      places.add(
        NearbyPlace(
          id: '${raw['type']}/${raw['id']}',
          name: name,
          type: _typeLabel(tags['shop'] as String? ?? ''),
          latitude: lat,
          longitude: lon,
          distanceMeters: distance,
          address: addressParts.join(', '),
        ),
      );
    }
    return _ranked(places);
  }

  /// De-duplicates, orders nearest-first and caps the list the UI receives.
  List<NearbyPlace> _ranked(List<NearbyPlace> places) {
    final dedup = <String>{};
    final unique = [
      for (final place in places)
        if (dedup.add(place.id)) place,
    ];
    unique.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    return unique.take(_maxPlaces).toList();
  }

  /// Compact failure reason for the diagnostic detail, never shown verbatim.
  String _shortError(Object error) {
    if (error is TimeoutException) return 'timeout';
    if (error is FormatException) return 'bad JSON';
    if (error is http.ClientException) return 'network error';
    return 'request failed';
  }

  double? _toDouble(Object? value) => switch (value) {
    num value => value.toDouble(),
    String value => double.tryParse(value),
    _ => null,
  };

  String _typeLabel(String type) {
    switch (type) {
      case 'supermarket':
        return 'Supermarket';
      case 'convenience':
        return 'Convenience store';
      case 'wholesale':
        return 'Wholesale';
      case 'greengrocer':
        return 'Greengrocer';
      default:
        return 'Store';
    }
  }

  void dispose() => _client.close();
}
