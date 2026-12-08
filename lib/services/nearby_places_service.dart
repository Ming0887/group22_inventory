import 'dart:async';
import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../models/nearby_place.dart';

/// Reads REAL OpenStreetMap shop features via public Overpass API.
/// Many entries are ordinary shops; we do NOT assert they are wholesalers.
/// Public Overpass can be slow or rate limited; production needs a contracted API.
class NearbyPlacesService {
  final http.Client _client = http.Client();
  static const radiusMeters = 5000;

  Future<List<NearbyPlace>> find(double latitude, double longitude) async {
    final query =
        '''
[out:json][timeout:25];
(
  nwr["shop"~"^(supermarket|convenience|wholesale|greengrocer)\$"](around:$radiusMeters,$latitude,$longitude);
);
out center tags;
''';
    http.Response? response;
    Object? lastError;
    // Public instances sometimes rate-limit requests. One alternate is provided.
    for (final endpoint in [
      'https://overpass-api.de/api/interpreter',
      'https://overpass.kumi.systems/api/interpreter',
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
            .timeout(const Duration(seconds: 23));
        if (candidate.statusCode == 200) {
          response = candidate;
          break;
        }
        lastError = 'HTTP ${candidate.statusCode}';
      } catch (e) {
        lastError = e;
      }
    }
    if (response == null) {
      throw StateError(
        'Map places service unavailable ($lastError). Try again shortly.',
      );
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final elements = (decoded['elements'] as List<dynamic>? ?? []);
    final places = <NearbyPlace>[];
    final dedup = <String>{};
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
      final id = '${raw['type']}/${raw['id']}';
      if (!dedup.add(id)) continue;
      final addressParts = [
        tags['addr:street'],
        tags['addr:city'],
      ].whereType<String>().where((value) => value.trim().isNotEmpty);
      places.add(
        NearbyPlace(
          id: id,
          name: name,
          type: _typeLabel(tags['shop'] as String? ?? ''),
          latitude: lat,
          longitude: lon,
          distanceMeters: distance,
          address: addressParts.join(', '),
        ),
      );
    }
    places.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    return places.take(40).toList();
  }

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
