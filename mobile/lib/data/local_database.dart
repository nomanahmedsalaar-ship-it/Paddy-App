import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

import 'purchase_record.dart';

class LocalDatabase {
  LocalDatabase({DatabaseFactory? factory, String? databasePath})
      : _factory = factory,
        _databasePath = databasePath;

  final DatabaseFactory? _factory;
  final String? _databasePath;
  Database? _database;
  Future<Database>? _databaseFuture;

  Future<Database> get database {
    final existing = _databaseFuture;
    if (existing != null) return existing;
    final opening = _openDatabase();
    _databaseFuture = opening;
    return opening;
  }

  Future<Database> _openDatabase() async {
    final factory = _factory ?? databaseFactory;
    final path = _databasePath ??
        p.join(await getDatabasesPath(), 'paddy_app_local.db');
    _database = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE purchases (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              supplier TEXT NOT NULL,
              variety TEXT NOT NULL,
              quantity TEXT NOT NULL,
              unit TEXT NOT NULL,
              rate TEXT NOT NULL,
              total_paisa INTEGER NOT NULL CHECK(total_paisa >= 0),
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute(
            'CREATE INDEX purchases_created_at_idx ON purchases(created_at)',
          );
        },
      ),
    );
    return _database!;
  }

  Future<int> insertPurchase(PurchaseRecord record) async {
    final db = await database;
    final values = record.toMap()..remove('id');
    return db.insert('purchases', values,
        conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<List<PurchaseRecord>> getPurchases() async {
    final db = await database;
    final rows = await db.query('purchases', orderBy: 'id DESC');
    return rows.map(PurchaseRecord.fromMap).toList(growable: false);
  }

  Future<void> close() async {
    final opening = _databaseFuture;
    _databaseFuture = null;
    _database = null;
    if (opening != null) {
      final db = await opening;
      await db.close();
    }
  }
}
