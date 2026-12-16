import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartstock/services/nearby_places_service.dart';

/// The Nearby screen used to crash with a raw `FormatException` because a
/// public Overpass mirror answered an outage with an HTML page and a 200
/// status. These tests pin the behaviour that replaced it.
void main() {
  const outagePage =
      '<?xml version="1.0" encoding="UTF-8"?>\n'
      '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Strict//EN" '
      '"http://www.w3.org/TR/xhtml1/DTD/xhtml1-strict.dtd">\n'
      '<html xmlns="http://www.w3.org/1999/xhtml"><body>'
      '<p>Too many requests</p></body></html>';

  test('an HTML outage page becomes a readable error, not a FormatException', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      return http.Response(
        outagePage,
        200,
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
    });
    final service = NearbyPlacesService(
      useFacilitiesTable: false,
      client: client,
    );

    await expectLater(
      service.find(3.0, 101.6),
      throwsA(isA<NearbyPlacesException>()),
    );
    // Every mirror is attempted before giving up.
    expect(calls, 4);
  });

  test('a JSON reply is parsed into ranked places', () async {
    final client = MockClient((request) async {
      return http.Response(
        '{"elements":[{"type":"node","id":1,"lat":3.001,"lon":101.601,'
        '"tags":{"name":"Nearby Mart","shop":"supermarket"}},'
        '{"type":"node","id":2,"lat":3.02,"lon":101.62,'
        '"tags":{"name":"Far Mart","shop":"convenience"}}]}',
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final service = NearbyPlacesService(
      useFacilitiesTable: false,
      client: client,
    );

    final places = await service.find(3.0, 101.6);

    expect(places, hasLength(2));
    expect(places.first.name, 'Nearby Mart');
    expect(places.first.type, 'Supermarket');
    // Nearest first.
    expect(places.first.distanceMeters, lessThan(places.last.distanceMeters));
  });

  test('an empty result set is not an error', () async {
    final client = MockClient((request) async {
      return http.Response(
        '{"elements":[]}',
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final service = NearbyPlacesService(
      useFacilitiesTable: false,
      client: client,
    );

    expect(await service.find(3.0, 101.6), isEmpty);
  });
}
