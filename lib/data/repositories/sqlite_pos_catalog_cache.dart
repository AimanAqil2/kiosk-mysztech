import 'dart:convert';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'pos_catalog_repository.dart';

/// App-private SQLite catalogue cache. It does not store tokens or orders.
class SqlitePosCatalogCache implements PosCatalogCache {
  SqlitePosCatalogCache(this.database);

  final Database database;

  static Future<SqlitePosCatalogCache> open({
    DatabaseFactory? factory,
    String? databasePath,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final location =
        databasePath ??
        path.join(await dbFactory.getDatabasesPath(), 'kiosk_pos_catalog.db');
    final database = await dbFactory.openDatabase(
      location,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE catalog_snapshots (scope TEXT PRIMARY KEY, snapshot_json TEXT NOT NULL)',
          );
        },
      ),
    );
    return SqlitePosCatalogCache(database);
  }

  @override
  Future<PosCatalogSnapshot?> read(String scope) async {
    final rows = await database.query(
      'catalog_snapshots',
      columns: ['snapshot_json'],
      where: 'scope = ?',
      whereArgs: [scope],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final snapshot = PosCatalogSnapshot.fromJson(
      jsonDecode(rows.single['snapshot_json'] as String)
          as Map<String, dynamic>,
    );
    if (snapshot.scope != scope) {
      throw const FormatException('Catalogue cache scope mismatch.');
    }
    return snapshot;
  }

  @override
  Future<void> write(PosCatalogSnapshot snapshot) async {
    await database.transaction((txn) async {
      await txn.insert('catalog_snapshots', {
        'scope': snapshot.scope,
        'snapshot_json': jsonEncode(snapshot.toJson()),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> close() => database.close();
}
