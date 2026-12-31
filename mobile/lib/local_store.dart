import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class PaddyPurchase {
  const PaddyPurchase({
    required this.id,
    required this.workspaceId,
    required this.supplier,
    required this.variety,
    required this.quantity,
    required this.unit,
    required this.rate,
    required this.total,
    required this.createdAt,
  });
  final String id, workspaceId, supplier, variety, unit;
  final double quantity, rate, total;
  final DateTime createdAt;

  factory PaddyPurchase.fromMap(Map<String, Object?> row) => PaddyPurchase(
    id: row['id']! as String,
    workspaceId: row['workspace_id']! as String,
    supplier: row['supplier']! as String,
    variety: row['variety']! as String,
    quantity: (row['quantity']! as num).toDouble(),
    unit: row['unit']! as String,
    rate: (row['rate_paisa']! as num).toInt() / 100,
    total: (row['total_paisa']! as num).toInt() / 100,
    createdAt: DateTime.parse(row['created_at']! as String),
  );
}

class PaddySale {
  const PaddySale({
    required this.id,
    required this.workspaceId,
    required this.customer,
    required this.variety,
    required this.quantity,
    required this.unit,
    required this.rate,
    required this.total,
    required this.paidPaisa,
    required this.createdAt,
  });
  final String id, workspaceId, customer, variety, unit;
  final double quantity, rate, total;
  final int paidPaisa;
  final DateTime createdAt;
  double get paid => paidPaisa / 100;
  double get balance => total - paid;

  factory PaddySale.fromMap(Map<String, Object?> row) => PaddySale(
    id: row['id']! as String,
    workspaceId: row['workspace_id']! as String,
    customer: row['customer']! as String,
    variety: row['variety']! as String,
    quantity: (row['quantity']! as num).toDouble(),
    unit: row['unit']! as String,
    rate: (row['rate_paisa']! as num).toInt() / 100,
    total: (row['total_paisa']! as num).toInt() / 100,
    paidPaisa: (row['paid_paisa']! as num).toInt(),
    createdAt: DateTime.parse(row['created_at']! as String),
  );
}

class PaddyStock {
  const PaddyStock({
    required this.variety,
    required this.unit,
    required this.purchased,
    required this.sold,
  });
  final String variety, unit;
  final double purchased, sold;
  double get available => purchased - sold;
}

class PaddyLocalStore {
  PaddyLocalStore._();
  static final PaddyLocalStore instance = PaddyLocalStore._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final root = await getDatabasesPath();
    _database = await openDatabase(
      p.join(root, 'paddy_app.db'),
      version: 2,
      onCreate: (db, version) async {
        await _createPurchases(db);
        await _createSales(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createSales(db);
      },
    );
    return _database!;
  }

  Future<void> _createPurchases(Database db) async {
    await db.execute('''
      CREATE TABLE purchases (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        supplier TEXT NOT NULL,
        variety TEXT NOT NULL,
        quantity REAL NOT NULL CHECK (quantity > 0),
        unit TEXT NOT NULL CHECK (unit IN ('Maund', 'Kg', 'Bora')),
        rate_paisa INTEGER NOT NULL CHECK (rate_paisa >= 0),
        total_paisa INTEGER NOT NULL CHECK (total_paisa >= 0),
        created_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
          CHECK (sync_status IN ('pending', 'synced', 'failed'))
      )
    ''');
    await db.execute(
      'CREATE INDEX purchases_workspace_date ON purchases(workspace_id, created_at DESC)',
    );
  }

  Future<void> _createSales(Database db) async {
    await db.execute('''
      CREATE TABLE sales (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        customer TEXT NOT NULL,
        variety TEXT NOT NULL,
        quantity REAL NOT NULL CHECK (quantity > 0),
        unit TEXT NOT NULL CHECK (unit IN ('Maund', 'Kg', 'Bora')),
        rate_paisa INTEGER NOT NULL CHECK (rate_paisa >= 0),
        total_paisa INTEGER NOT NULL CHECK (total_paisa >= 0),
        paid_paisa INTEGER NOT NULL CHECK (paid_paisa >= 0 AND paid_paisa <= total_paisa),
        created_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
          CHECK (sync_status IN ('pending', 'synced', 'failed'))
      )
    ''');
    await db.execute(
      'CREATE INDEX sales_workspace_date ON sales(workspace_id, created_at DESC)',
    );
  }

  Future<void> addPurchase({
    required String id,
    required String workspaceId,
    required String supplier,
    required String variety,
    required double quantity,
    required String unit,
    required double rate,
    required double total,
    required DateTime createdAt,
  }) async {
    final db = await database;
    await db.insert('purchases', {
      'id': id,
      'workspace_id': workspaceId,
      'supplier': supplier.trim(),
      'variety': variety.trim(),
      'quantity': quantity,
      'unit': unit,
      'rate_paisa': (rate * 100).round(),
      'total_paisa': (total * 100).round(),
      'created_at': createdAt.toUtc().toIso8601String(),
      'sync_status': 'pending',
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<List<PaddyPurchase>> purchasesForWorkspace(String workspaceId) async {
    final db = await database;
    final rows = await db.query(
      'purchases',
      where: 'workspace_id = ?',
      whereArgs: [workspaceId],
      orderBy: 'created_at DESC',
    );
    return rows.map(PaddyPurchase.fromMap).toList(growable: false);
  }

  Future<double> totalPurchases(String workspaceId) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(total_paisa), 0) AS amount FROM purchases WHERE workspace_id = ?',
      [workspaceId],
    );
    return (rows.single['amount']! as num).toInt() / 100;
  }

  Future<void> addSale({
    required String id,
    required String workspaceId,
    required String customer,
    required String variety,
    required double quantity,
    required String unit,
    required double rate,
    required double total,
    required double paid,
    required DateTime createdAt,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final purchased = await txn.rawQuery(
        'SELECT COALESCE(SUM(quantity), 0) AS amount FROM purchases '
        'WHERE workspace_id = ? AND variety = ? AND unit = ?',
        [workspaceId, variety.trim(), unit],
      );
      final sold = await txn.rawQuery(
        'SELECT COALESCE(SUM(quantity), 0) AS amount FROM sales '
        'WHERE workspace_id = ? AND variety = ? AND unit = ?',
        [workspaceId, variety.trim(), unit],
      );
      final available =
          (purchased.single['amount']! as num).toDouble() -
          (sold.single['amount']! as num).toDouble();
      if (quantity > available + 0.0000001) {
        throw StateError(
          'Stock kam hai. Available: ' + available.toString() + ' ' + unit,
        );
      }
      await txn.insert('sales', {
        'id': id,
        'workspace_id': workspaceId,
        'customer': customer.trim(),
        'variety': variety.trim(),
        'quantity': quantity,
        'unit': unit,
        'rate_paisa': (rate * 100).round(),
        'total_paisa': (total * 100).round(),
        'paid_paisa': (paid * 100).round(),
        'created_at': createdAt.toUtc().toIso8601String(),
        'sync_status': 'pending',
      }, conflictAlgorithm: ConflictAlgorithm.abort);
    });
  }

  Future<List<PaddySale>> salesForWorkspace(String workspaceId) async {
    final db = await database;
    final rows = await db.query(
      'sales',
      where: 'workspace_id = ?',
      whereArgs: [workspaceId],
      orderBy: 'created_at DESC',
    );
    return rows.map(PaddySale.fromMap).toList(growable: false);
  }

  Future<double> totalSales(String workspaceId) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(total_paisa), 0) AS amount FROM sales WHERE workspace_id = ?',
      [workspaceId],
    );
    return (rows.single['amount']! as num).toInt() / 100;
  }

  Future<double> totalReceivables(String workspaceId) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(total_paisa - paid_paisa), 0) AS amount '
      'FROM sales WHERE workspace_id = ?',
      [workspaceId],
    );
    return (rows.single['amount']! as num).toInt() / 100;
  }

  Future<List<PaddyStock>> stockForWorkspace(String workspaceId) async {
    final db = await database;
    final purchases = await db.rawQuery(
      'SELECT variety, unit, SUM(quantity) AS quantity FROM purchases '
      'WHERE workspace_id = ? GROUP BY variety, unit',
      [workspaceId],
    );
    final sales = await db.rawQuery(
      'SELECT variety, unit, SUM(quantity) AS quantity FROM sales '
      'WHERE workspace_id = ? GROUP BY variety, unit',
      [workspaceId],
    );
    final totals = <String, Map<String, double>>{};
    for (final row in purchases) {
      final key = (row['variety']! as String) + '::' + (row['unit']! as String);
      totals[key] = {
        'purchased': (row['quantity']! as num).toDouble(),
        'sold': 0,
      };
    }
    for (final row in sales) {
      final key = (row['variety']! as String) + '::' + (row['unit']! as String);
      final item = totals.putIfAbsent(key, () => {'purchased': 0, 'sold': 0});
      item['sold'] = (row['quantity']! as num).toDouble();
    }
    return totals.entries.map((entry) {
      final parts = entry.key.split('::');
      return PaddyStock(
        variety: parts[0],
        unit: parts[1],
        purchased: entry.value['purchased']!,
        sold: entry.value['sold']!,
      );
    }).toList(growable: false);
  }
}
