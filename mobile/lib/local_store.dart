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

  final String id;
  final String workspaceId;
  final String supplier;
  final String variety;
  final double quantity;
  final String unit;
  final double rate;
  final double total;
  final DateTime createdAt;

  factory PaddyPurchase.fromMap(Map<String, Object?> map) => PaddyPurchase(
    id: map['id']! as String,
    workspaceId: map['workspace_id']! as String,
    supplier: map['supplier']! as String,
    variety: map['variety']! as String,
    quantity: (map['quantity']! as num).toDouble(),
    unit: map['unit']! as String,
    rate: (map['rate_paisa']! as num).toInt() / 100,
    total: (map['total_paisa']! as num).toInt() / 100,
    createdAt: DateTime.parse(map['created_at']! as String),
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

  final String id;
  final String workspaceId;
  final String customer;
  final String variety;
  final double quantity;
  final String unit;
  final double rate;
  final double total;
  final int paidPaisa;
  final DateTime createdAt;

  double get paid => paidPaisa / 100;
  double get balance => total - paid;

  factory PaddySale.fromMap(Map<String, Object?> map) => PaddySale(
    id: map['id']! as String,
    workspaceId: map['workspace_id']! as String,
    customer: map['customer']! as String,
    variety: map['variety']! as String,
    quantity: (map['quantity']! as num).toDouble(),
    unit: map['unit']! as String,
    rate: (map['rate_paisa']! as num).toInt() / 100,
    total: (map['total_paisa']! as num).toInt() / 100,
    paidPaisa: (map['paid_paisa']! as num).toInt(),
    createdAt: DateTime.parse(map['created_at']! as String),
  );
}

class PaddyStock {
  const PaddyStock({
    required this.variety,
    required this.unit,
    required this.purchased,
    required this.sold,
  });
  final String variety;
  final String unit;
  final double purchased;
  final double sold;
  double get available => purchased - sold;
}

class PaddyLocalStore {
  PaddyLocalStore._();

  static final PaddyLocalStore instance = PaddyLocalStore._();
  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) return existing;
    final root = await getDatabasesPath();
    final db = await openDatabase(
      p.join(root, 'paddy_app.db'),
      version: 2,
      onCreate: (database, version) async {
        await database.execute('''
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
        await database.execute(
          'CREATE INDEX purchases_workspace_date '
          'ON purchases(workspace_id, created_at DESC)',
        );
      },
    );
    _database = db;
    return db;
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
      'SELECT COALESCE(SUM(total_paisa), 0) AS amount '
      'FROM purchases WHERE workspace_id = ?',
      [workspaceId],
    );
    return (rows.single['amount']! as num).toInt() / 100;
  }
}
