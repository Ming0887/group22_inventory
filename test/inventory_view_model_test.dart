import 'package:flutter_test/flutter_test.dart';
import 'package:smartstock/models/product.dart';
import 'package:smartstock/services/inventory_api_service.dart';
import 'package:smartstock/services/inventory_database.dart';
import 'package:smartstock/services/product_image_storage.dart';
import 'package:smartstock/viewmodels/inventory_view_model.dart';
import 'package:sqflite/sqflite.dart';

/// Hand-written fakes: the project deliberately has no mocking package, and the
/// ViewModel only needs three collaborators to be exercised end to end.
///
/// The fake database mirrors the two behaviours the queue depends on: rows get
/// an auto-increment id on insert, and pending operations are kept oldest-first.
class _FakeDatabase implements InventoryDatabase {
  _FakeDatabase({List<Product>? initial}) : rows = initial ?? <Product>[];

  List<Product> rows;
  Object? allError;
  int allCalls = 0;
  int insertCalls = 0;
  final List<Product> inserted = [];
  final List<PendingOp> pending = [];
  int _nextRowId = 1000;
  int _nextOpId = 1;

  @override
  String get ownerKey => 'test';

  @override
  Future<Database> get database async => throw UnimplementedError();

  @override
  Future<List<Product>> all() async {
    allCalls++;
    final failure = allError;
    if (failure != null) throw failure;
    return List<Product>.from(rows);
  }

  @override
  Future<int> insert(Product product) async {
    insertCalls++;
    inserted.add(product);
    final id = product.id ?? _nextRowId++;
    rows = [...rows.where((item) => item.id != id), product.copyWith(id: id)];
    return id;
  }

  @override
  Future<void> replaceAll(List<Product> products) async {
    rows = List<Product>.from(products);
  }

  @override
  Future<void> update(Product product) async {
    rows = [
      for (final item in rows)
        if (item.id == product.id) product else item,
    ];
  }

  @override
  Future<void> delete(int id) async {
    rows = rows.where((item) => item.id != id).toList();
  }

  @override
  Future<void> close() async {}

  @override
  Future<int> enqueuePendingOp(
    String op,
    String clientRef,
    Map<String, Object?> payload,
  ) async {
    final id = _nextOpId++;
    pending.add(
      PendingOp(
        id: id,
        op: op,
        clientRef: clientRef,
        payload: payload,
        retryCount: 0,
        createdAt: '2026-12-16T00:00:0${id % 10}Z',
      ),
    );
    return id;
  }

  @override
  Future<List<PendingOp>> fetchPendingOps() async =>
      List<PendingOp>.from(pending);

  @override
  Future<void> deletePendingOp(int id) async {
    pending.removeWhere((op) => op.id == id);
  }

  @override
  Future<void> incrementPendingOpRetry(int id) async {
    final index = pending.indexWhere((op) => op.id == id);
    if (index < 0) return;
    final op = pending[index];
    pending[index] = PendingOp(
      id: op.id,
      op: op.op,
      clientRef: op.clientRef,
      payload: op.payload,
      retryCount: op.retryCount + 1,
      createdAt: op.createdAt,
    );
  }

  @override
  Future<int> pendingOpCount() async => pending.length;
}

class _FakePhotos implements ProductImageStorage {
  final List<String> removed = [];

  @override
  String get ownerKey => 'test';

  @override
  Future<String> keep(String path) async => path;

  @override
  Future<void> removeIfManaged(String path) async {
    removed.add(path);
  }
}

class _FakeApi implements InventoryApiService {
  /// The ViewModel only takes the cloud path, so the fake always reports a
  /// remote backend.
  @override
  bool get hasRemoteBackend => true;

  List<Product> remoteProducts = [];
  Object? fetchError;
  Object? createError;
  int fetchCalls = 0;
  int createCalls = 0;
  String? lastClientRef;
  final List<int> deleted = [];

  @override
  Future<List<Product>> fetchProducts(String token) async {
    fetchCalls++;
    final failure = fetchError;
    if (failure != null) throw failure;
    return List<Product>.from(remoteProducts);
  }

  @override
  Future<Product> create(
    Product draft, {
    required String token,
    String? clientRef,
  }) async {
    createCalls++;
    lastClientRef = clientRef;
    final failure = createError;
    if (failure != null) throw failure;
    return draft.copyWith(id: 99);
  }

  @override
  Future<Product> update(Product draft, {required String token}) async {
    final failure = createError;
    if (failure != null) throw failure;
    return draft.copyWith(id: 99);
  }

  @override
  Future<void> delete(int id, {required String token}) async {
    final failure = createError;
    if (failure != null) throw failure;
    deleted.add(id);
  }
}

Product _product({
  int? id,
  String name = 'Milk',
  int quantity = 10,
  int minStock = 2,
}) => Product(
  id: id,
  name: name,
  category: 'Dairy',
  sku: 'SKU-$name',
  quantity: quantity,
  minStock: minStock,
  expiryDate: DateTime.now().add(const Duration(days: 30)),
);

void main() {
  group('InventoryViewModel', () {
    test('load fills products from the local cache then the API', () async {
      final database = _FakeDatabase(initial: [_product(id: 1, name: 'Local')]);
      final api = _FakeApi()
        ..remoteProducts = [
          _product(id: 2, name: 'Cloud A'),
          _product(id: 3, name: 'Cloud B'),
        ];
      final viewModel = InventoryViewModel(
        database: database,
        photos: _FakePhotos(),
        api: api,
      );

      await viewModel.load(token: 'token-123');

      expect(viewModel.isLoading, isFalse);
      expect(viewModel.error, isNull);
      expect(api.fetchCalls, 1);
      expect(viewModel.products.map((item) => item.name), [
        'Cloud A',
        'Cloud B',
      ]);
      // A server payload is authoritative, so the stale local row is replaced.
      expect(database.rows, hasLength(2));
      expect(viewModel.isOffline, isFalse);
    });

    test('load surfaces a cache failure without throwing', () async {
      final database = _FakeDatabase()..allError = Exception('disk offline');
      final api = _FakeApi();
      final viewModel = InventoryViewModel(
        database: database,
        photos: _FakePhotos(),
        api: api,
      );

      await viewModel.load();

      expect(viewModel.isLoading, isFalse);
      expect(viewModel.error, contains('Unable to open offline inventory'));
      expect(viewModel.products, isEmpty);
      // Without a token the API must not be touched.
      expect(api.fetchCalls, 0);
    });

    test('addProduct persists locally, syncs, and clears the queue', () async {
      final database = _FakeDatabase();
      final photos = _FakePhotos();
      final api = _FakeApi();
      final viewModel = InventoryViewModel(
        database: database,
        photos: photos,
        api: api,
      );

      await viewModel.addProduct(_product(name: 'Yoghurt'));

      // Two inserts: the temporary local row, then the row re-keyed to the id
      // the backend returned.
      expect(database.insertCalls, 2);
      expect(database.inserted.first.id, isNull);
      expect(database.rows.single.id, 99);
      expect(database.rows.single.name, 'Yoghurt');
      expect(api.lastClientRef, isNotNull);
      expect(viewModel.pendingOpsCount, 0);
      expect(database.pending, isEmpty);
      expect(photos.removed, isEmpty);
    });

    test('a rejected token raises sessionExpired until acknowledged', () async {
      final database = _FakeDatabase();
      final api = _FakeApi()
        ..fetchError = const SessionExpiredException('token expired');
      final viewModel = InventoryViewModel(
        database: database,
        photos: _FakePhotos(),
        api: api,
      );
      var notifications = 0;
      viewModel.addListener(() => notifications++);

      await viewModel.refreshFromApi('stale-token');

      expect(viewModel.sessionExpired, isTrue);
      expect(viewModel.error, contains('Could not refresh inventory from API'));
      expect(notifications, greaterThan(0));

      final beforeAcknowledge = notifications;
      viewModel.acknowledgeSessionExpired();

      expect(viewModel.sessionExpired, isFalse);
      expect(notifications, greaterThan(beforeAcknowledge));

      // Acknowledging twice must not keep notifying listeners.
      final afterAcknowledge = notifications;
      viewModel.acknowledgeSessionExpired();
      expect(notifications, afterAcknowledge);
    });

    test('an offline create stays in the cache and in the queue', () async {
      final database = _FakeDatabase();
      final api = _FakeApi()..createError = Exception('network unreachable');
      final viewModel = InventoryViewModel(
        database: database,
        photos: _FakePhotos(),
        api: api,
      );

      await viewModel.addProduct(_product(name: 'Yoghurt'));

      // The user's edit survives: the row is on screen and the operation is
      // still queued for the next successful sync.
      expect(database.rows.single.name, 'Yoghurt');
      expect(viewModel.products.single.name, 'Yoghurt');
      expect(viewModel.pendingOpsCount, 1);
      expect(database.pending.single.op, 'create');
      expect(database.pending.single.clientRef, isNotEmpty);
      expect(viewModel.isOffline, isTrue);
      expect(viewModel.syncPending, isFalse);
    });

    test('flushPendingOps replays the queue and adopts the cloud id', () async {
      final database = _FakeDatabase();
      final api = _FakeApi()..createError = Exception('network unreachable');
      final viewModel = InventoryViewModel(
        database: database,
        photos: _FakePhotos(),
        api: api,
      );
      await viewModel.addProduct(_product(name: 'Yoghurt'));
      expect(viewModel.pendingOpsCount, 1);

      api.createError = null;
      await viewModel.flushPendingOps();

      expect(viewModel.pendingOpsCount, 0);
      expect(database.pending, isEmpty);
      // The temporary local row was replaced by the server-assigned id, so later
      // edits and deletes target the row the backend knows about.
      expect(viewModel.products.single.id, 99);
      expect(viewModel.products.single.name, 'Yoghurt');
      expect(database.rows.single.id, 99);
      expect(api.createCalls, 2);
    });

    test(
      'a failed replay keeps the queue and increments retry_count',
      () async {
        final database = _FakeDatabase();
        final api = _FakeApi()..createError = Exception('network unreachable');
        final viewModel = InventoryViewModel(
          database: database,
          photos: _FakePhotos(),
          api: api,
        );

        await viewModel.addProduct(_product(name: 'Yoghurt'));
        expect(database.pending.single.retryCount, 1);

        // Still offline: the operation must not be dropped or reordered.
        await viewModel.flushPendingOps();

        expect(viewModel.pendingOpsCount, 1);
        expect(database.pending.single.retryCount, 2);
        expect(database.pending.single.op, 'create');
        expect(database.rows.single.name, 'Yoghurt');
      },
    );

    test('addProduct refuses a name that is already in the inventory', () async {
      final database = _FakeDatabase(
        initial: [_product(id: 1, name: 'Cheese')],
      );
      final api = _FakeApi();
      final viewModel = InventoryViewModel(
        database: database,
        photos: _FakePhotos(),
        api: api,
      );
      await viewModel.load();

      // Case and surrounding whitespace are not a different product.
      await expectLater(
        viewModel.addProduct(_product(name: '  cheese ')),
        throwsA(isA<DuplicateProductNameException>()),
      );

      expect(database.rows.single.name, 'Cheese');
      expect(database.insertCalls, 0);
      expect(api.createCalls, 0);
      expect(viewModel.pendingOpsCount, 0);
    });

    test('updateProduct refuses a name another product already owns', () async {
      final database = _FakeDatabase(
        initial: [
          _product(id: 1, name: 'Cheese'),
          _product(id: 2, name: 'Butter'),
        ],
      );
      final viewModel = InventoryViewModel(
        database: database,
        photos: _FakePhotos(),
        api: _FakeApi(),
      );
      await viewModel.load();

      await expectLater(
        viewModel.updateProduct(_product(id: 2, name: 'CHEESE')),
        throwsA(isA<DuplicateProductNameException>()),
      );

      expect(database.rows.map((item) => item.name), ['Cheese', 'Butter']);
    });

    test('updateProduct may resubmit its own name', () async {
      final database = _FakeDatabase(
        initial: [
          _product(id: 1, name: 'Cheese'),
          _product(id: 2, name: 'Butter', quantity: 4),
        ],
      );
      final viewModel = InventoryViewModel(
        database: database,
        photos: _FakePhotos(),
        api: _FakeApi(),
      );
      await viewModel.load();

      await viewModel.updateProduct(_product(id: 2, name: 'Butter', quantity: 9));

      // The fake backend re-keys the row, so look it up by name.
      expect(viewModel.products.singleWhere((item) => item.name == 'Butter').quantity, 9);
    });

    test('a replay refused by the server drops the draft and reports it',
        () async {
      final database = _FakeDatabase();
      final api = _FakeApi()..createError = Exception('network unreachable');
      final viewModel = InventoryViewModel(
        database: database,
        photos: _FakePhotos(),
        api: api,
      );
      await viewModel.addProduct(_product(name: 'Cheese'));
      expect(viewModel.pendingOpsCount, 1);

      // The other device added "Cheese" in the meantime, so the server answers
      // 409 on the replay: retrying can never succeed.
      api.createError = DuplicateProductNameException('Cheese');
      await viewModel.flushPendingOps();

      expect(viewModel.pendingOpsCount, 0);
      expect(database.pending, isEmpty);
      expect(viewModel.products, isEmpty);
      expect(viewModel.rejectedDuplicateNames, ['Cheese']);
    });
  });
}
