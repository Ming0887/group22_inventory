import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartstock/models/product.dart';
import 'package:smartstock/services/inventory_api_service.dart';

void main() {
  const token = 'access-token';
  final product = Product(
    id: 12,
    name: 'Yogurt',
    category: 'Dairy',
    sku: 'DY-12',
    quantity: 3,
    minStock: 5,
    expiryDate: DateTime(2031, 4, 5),
    imagePath: '/device/yogurt.jpg',
    notes: 'Chilled shelf',
  );

  InventoryApiService serviceFor(
    Future<http.Response> Function(http.Request) handler,
  ) => InventoryApiService(
    client: MockClient(handler),
    baseUrl: Uri.parse('https://inventory.example.test/api/'),
    useSupabase: false,
  );

  test('fetches dashboard inventory with the bearer token', () async {
    final service = serviceFor((request) async {
      expect(request.method, 'GET');
      expect(
        request.url.toString(),
        'https://inventory.example.test/api/products',
      );
      expect(request.headers['authorization'], 'Bearer $token');
      return http.Response(
        jsonEncode({
          'products': [
            {
              'id': 12,
              'name': 'Yogurt',
              'category': 'Dairy',
              'sku': 'DY-12',
              'quantity': 3,
              'min_stock': 5,
              'expiry_date': '2031-04-05',
              'image_path': '',
              'notes': 'Chilled shelf',
            },
          ],
        }),
        200,
      );
    });

    final products = await service.fetchProducts(token);

    expect(products, hasLength(1));
    expect(products.single.name, 'Yogurt');
    expect(products.single.minStock, 5);
  });

  test('sends authenticated create, update, and delete requests', () async {
    final requests = <http.Request>[];
    final service = serviceFor((request) async {
      requests.add(request);
      if (request.method == 'POST') {
        return http.Response(
          jsonEncode({...product.toApiMap(), 'id': 12}),
          201,
        );
      }
      if (request.method == 'PUT') {
        return http.Response(
          jsonEncode({...product.toApiMap(), 'id': 12}),
          200,
        );
      }
      return http.Response('', 204);
    });

    final created = await service.create(
      product.copyWith(id: null),
      token: token,
    );
    final updated = await service.update(product, token: token);
    await service.delete(product.id!, token: token);

    expect(created.id, 12);
    expect(updated.id, 12);
    expect(requests.map((request) => request.method), [
      'POST',
      'PUT',
      'DELETE',
    ]);
    expect(requests[0].url.path, '/api/products');
    expect(requests[1].url.path, '/api/products/12');
    expect(requests[2].headers['authorization'], 'Bearer $token');
    expect(jsonDecode(requests[0].body)['minStock'], 5);
  });

  test('rejects a missing session token before issuing a request', () async {
    final service = serviceFor(
      (_) async => fail('A request must not be made without a token'),
    );

    expect(() => service.fetchProducts(''), throwsA(isA<StateError>()));
  });
}
