import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';
import '../models/product.dart';

/// Thrown when the backend rejects the caller's credentials (HTTP 401 or a
/// Supabase auth failure). The UI layer uses this signal to force a re-login
/// instead of showing a generic "network failed" message.
class SessionExpiredException implements Exception {
  final String message;
  const SessionExpiredException([
    this.message = 'Your session has expired. Please sign in again.',
  ]);

  @override
  String toString() => message;
}

/// REST adapter used when API_BASE_URL is supplied. The SQLite database remains
/// the offline cache and is rendered immediately while a refresh is in flight.
class InventoryApiService {
  final http.Client _client;
  final Uri? _baseUrl;
  final bool? _useSupabaseOverride;

  InventoryApiService({http.Client? client, Uri? baseUrl, bool? useSupabase})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl,
      _useSupabaseOverride = useSupabase;

  bool get _usesSupabase => _useSupabaseOverride ?? AppConfig.usesSupabase;

  bool get _usesRemoteApi =>
      !_usesSupabase && (_baseUrl != null || AppConfig.usesRemoteApi);

  bool get hasRemoteBackend => _usesSupabase || _usesRemoteApi;

  Uri get _apiBaseUrl => _baseUrl ?? Uri.parse(AppConfig.apiBaseUrl);

  Uri _endpoint(String path) {
    final base = _apiBaseUrl.toString().replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$base/$path');
  }

  Future<List<Product>> fetchProducts(String token) async {
    if (_usesSupabase) {
      try {
        final rows = await Supabase.instance.client
            .from('products')
            .select()
            .order('name');
        return (rows as List<dynamic>)
            .whereType<Map>()
            .map((raw) => _fromRemote(Map<String, dynamic>.from(raw)))
            .toList();
      } on AuthException catch (e) {
        throw _sessionExpired(e);
      } catch (e) {
        throw StateError('Supabase inventory request failed: $e');
      }
    }
    if (!_usesRemoteApi) return const [];
    final decoded = await _request('GET', 'products', token: token);
    final rows = decoded is List
        ? decoded
        : (decoded is Map ? decoded['products'] : null);
    if (rows is! List) {
      throw StateError('Inventory API returned invalid product data.');
    }
    return rows
        .whereType<Map>()
        .map(
          (raw) => _fromRemote(
            raw.map((key, value) => MapEntry(key.toString(), value)),
          ),
        )
        .toList();
  }

  /// [clientRef] is the queued operation's idempotency key. Supabase stores it
  /// in `products.client_ref`, whose unique index makes a replayed insert a
  /// no-op instead of a duplicate product.
  Future<Product> create(
    Product draft, {
    required String token,
    String? clientRef,
  }) async {
    if (_usesSupabase) {
      try {
        final row = await Supabase.instance.client
            .from('products')
            .insert(await _toSupabase(draft, clientRef: clientRef))
            .select()
            .single();
        return _fromRemote(Map<String, dynamic>.from(row));
      } on AuthException catch (e) {
        throw _sessionExpired(e);
      } on PostgrestException catch (e) {
        _throwWriteFailure(e, draft);
      }
    }
    if (!_usesRemoteApi) return draft;
    // The FastAPI schema rejects unknown fields (`extra="forbid"`), so the
    // idempotency key is only sent to Supabase, whose column exists.
    final decoded = await _request(
      'POST',
      'products',
      token: token,
      body: draft.toApiMap(),
    );
    return _productFromResponse(decoded, fallback: draft);
  }

  Future<Product> update(Product draft, {required String token}) async {
    if (draft.id == null) {
      throw StateError('Cannot update a product without an ID.');
    }
    if (_usesSupabase) {
      try {
        final row = await Supabase.instance.client
            .from('products')
            .update(await _toSupabase(draft))
            .eq('id', draft.id!)
            .select()
            .single();
        return _fromRemote(Map<String, dynamic>.from(row));
      } on AuthException catch (e) {
        throw _sessionExpired(e);
      } on PostgrestException catch (e) {
        _throwWriteFailure(e, draft);
      }
    }
    if (!_usesRemoteApi) return draft;
    final decoded = await _request(
      'PUT',
      'products/${draft.id}',
      token: token,
      body: draft.toApiMap(),
    );
    return _productFromResponse(decoded, fallback: draft);
  }

  Future<void> delete(int id, {required String token}) async {
    if (_usesSupabase) {
      try {
        await Supabase.instance.client.from('products').delete().eq('id', id);
        return;
      } on AuthException catch (e) {
        throw _sessionExpired(e);
      }
    }
    if (_usesRemoteApi) {
      await _request('DELETE', 'products/$id', token: token);
    }
  }

  SessionExpiredException _sessionExpired(Object error) {
    final message = error.toString().trim();
    return SessionExpiredException(
      message.isEmpty
          ? 'Your session has expired. Please sign in again.'
          : message,
    );
  }

  /// A rejected write can mean two very different things: the row is a replay
  /// of a create that already landed (idempotent, harmless) or the name is
  /// already taken by another product (a real conflict). Only the second one
  /// deserves to surface, so the two unique indexes are matched by name.
  Never _throwWriteFailure(PostgrestException error, Product draft) {
    if (_isDuplicateNameConflict(error)) {
      throw DuplicateProductNameException(draft.name);
    }
    throw StateError(error.message);
  }

  bool _isDuplicateNameConflict(PostgrestException error) {
    if (error.code != '23505') return false;
    final detail = '${error.message} ${error.details ?? ''}'.toLowerCase();
    // `products_user_client_ref_idx` is the idempotency index, not a name
    // conflict, and it is handled by the replay path instead.
    return detail.contains('products_unique_name_idx') ||
        detail.contains('products_user_name_unique_idx') ||
        detail.contains('lower(btrim(name))') ||
        detail.contains('lower(trim(name))');
  }

  Future<Object?> _request(
    String method,
    String path, {
    required String token,
    Map<String, Object?>? body,
  }) async {
    if (token.trim().isEmpty) {
      throw StateError('Your session token is missing. Please sign in again.');
    }
    final request = http.Request(method, _endpoint(path))
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      });
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 20));
    final response = await http.Response.fromStream(streamed);
    Object? decoded;
    if (response.body.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        if (response.statusCode >= 200 && response.statusCode < 300) {
          throw StateError('Inventory API returned invalid JSON data.');
        }
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      // FastAPI reports the reason in `detail`; older code paths used `error`.
      final raw = decoded is Map
          ? (decoded['error'] ?? decoded['detail'])
          : null;
      final message = raw != null
          ? raw.toString()
          : 'Inventory API returned HTTP ${response.statusCode}.';
      if (response.statusCode == 401) {
        throw SessionExpiredException(message);
      }
      // 409 with "already exists" is the one-row-per-name rule, reported by
      // FastAPI as a 409 instead of a schema-level 502.
      if (response.statusCode == 409 &&
          message.toLowerCase().contains('already exists')) {
        throw DuplicateProductNameException('');
      }
      throw StateError(message);
    }
    return decoded;
  }

  Product _productFromResponse(Object? decoded, {required Product fallback}) {
    final row = decoded is Map && decoded['product'] is Map
        ? decoded['product']
        : decoded;
    if (row is! Map) return fallback;
    return _fromRemote(
      row.map((key, value) => MapEntry(key.toString(), value)),
    );
  }

  Future<Map<String, Object>> _toSupabase(
    Product product, {
    String? clientRef,
  }) async => {
    'name': product.name,
    'category': product.category,
    'sku': product.sku,
    'quantity': product.quantity,
    'min_stock': product.minStock,
    'expiry_date': product.expiryDate.toIso8601String().substring(0, 10),
    'image_url': await _uploadImage(product.imagePath),
    'notes': product.notes,
    if (clientRef != null && clientRef.isNotEmpty) 'client_ref': clientRef,
  };

  Future<String> _uploadImage(String path) async {
    if (path.isEmpty ||
        path.startsWith('http://') ||
        path.startsWith('https://')) {
      return path;
    }
    final file = File(path);
    if (!await file.exists()) {
      return '';
    }
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('You must sign in before uploading a product image.');
    }
    final extension = path.contains('.')
        ? path.split('.').last.toLowerCase()
        : 'jpg';
    final objectPath =
        '$userId/${DateTime.now().microsecondsSinceEpoch}.$extension';
    await Supabase.instance.client.storage
        .from('product-images')
        .upload(
          objectPath,
          file,
          fileOptions: const FileOptions(upsert: false),
        );
    return Supabase.instance.client.storage
        .from('product-images')
        .getPublicUrl(objectPath);
  }

  Product _fromRemote(Map<String, dynamic> item) {
    final expiry = DateTime.tryParse(
      (item['expiryDate'] ?? item['expiry_date'] ?? '').toString(),
    );
    if (expiry == null) {
      throw StateError(
        'A product returned by the API has no valid expiry date.',
      );
    }
    return Product(
      id: _intValue(item['id']),
      name: item['name']?.toString() ?? '',
      category: item['category']?.toString() ?? 'Others',
      sku: item['sku']?.toString() ?? '',
      quantity: _intValue(item['quantity']) ?? 0,
      minStock: _intValue(item['minStock'] ?? item['min_stock']) ?? 0,
      expiryDate: expiry,
      imagePath:
          (item['imagePath'] ?? item['image_url'] ?? item['image_path'])
              ?.toString() ??
          '',
      notes: item['notes']?.toString() ?? '',
    );
  }

  int? _intValue(Object? value) => switch (value) {
    int value => value,
    num value => value.toInt(),
    String value => int.tryParse(value),
    _ => null,
  };
}
