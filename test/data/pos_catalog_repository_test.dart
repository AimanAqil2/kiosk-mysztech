import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kiosk/data/repositories/pos_catalog_repository.dart';
import 'package:kiosk/data/repositories/sqlite_pos_catalog_cache.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late SqlitePosCatalogCache cache;

  setUpAll(sqfliteFfiInit);
  setUp(() async {
    cache = await SqlitePosCatalogCache.open(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
  });
  tearDown(() => cache.close());

  http.Response response({int lastPage = 1}) => http.Response(
    jsonEncode({
      'is_success': true,
      'data': [
        {
          'id': 'item-1',
          'name': 'Hoodie',
          'barcode': '01234',
          'price': '79.00',
          'cost': '10.00',
          'access_token': 'secret',
        },
      ],
      'paginator': {'lastPage': '$lastPage'},
    }),
    200,
    headers: {'content-type': 'application/json'},
  );

  PosCatalogRepository repository(
    http.Client client, {
    String scope = 'company-1/outlet-1',
  }) => PosCatalogRepository(
    baseUri: Uri.parse('https://example.invalid/api'),
    scope: scope,
    client: client,
    cache: cache,
    headers: () async => {'Authorization': 'Bearer test-token'},
  );

  test(
    'fetches documented resources and stores filtered data in SQLite',
    () async {
      final paths = <String>[];
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.headers['Authorization'], 'Bearer test-token');
        paths.add(request.url.path);
        return response();
      });
      addTearDown(client.close);
      final repo = repository(client);
      final result = await repo.refresh();
      expect(paths.length, PosCatalogResource.values.length);
      expect(paths, contains('/api/v2/items/list'));
      expect(paths, contains('/api/v2/variant-options/list'));
      final item = result.resources['items']!.single;
      expect(item['barcode'], '01234');
      expect(item['price'], '79.00');
      expect(item.containsKey('cost'), isFalse);
      expect(item.containsKey('access_token'), isFalse);
      final stored = await repo.readCached();
      expect(stored!.toJson(), result.toJson());
      expect(jsonEncode(stored.toJson()), isNot(contains('test-token')));
      expect(
        await repository(client, scope: 'company-1/outlet-2').readCached(),
        isNull,
      );
    },
  );

  test('multi-page response does not replace existing cache', () async {
    final seedClient = MockClient((_) async => response());
    final repo = repository(seedClient);
    final previous = await repo.refresh();
    seedClient.close();
    final client = MockClient((_) async => response(lastPage: 2));
    addTearDown(client.close);
    final failing = repository(client);
    await expectLater(failing.refresh(), throwsStateError);
    expect((await failing.readCached())!.toJson(), previous.toJson());
  });

  test('rejects unsuccessful responses without saving partial data', () async {
    final client = MockClient(
      (request) async => request.url.path.contains('categories')
          ? http.Response('unauthorized', 401)
          : response(),
    );
    addTearDown(client.close);
    final repo = repository(client);
    await expectLater(repo.refresh(), throwsStateError);
    expect(await repo.readCached(), isNull);
  });

  test('refuses insecure base URLs', () {
    final client = MockClient((_) async => response());
    addTearDown(client.close);
    expect(
      () => PosCatalogRepository(
        baseUri: Uri.parse('http://example.invalid/api'),
        scope: 'outlet',
        client: client,
        cache: cache,
        headers: () async => {},
      ),
      throwsArgumentError,
    );
  });
}
