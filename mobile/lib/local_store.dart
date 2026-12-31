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

class PaddyPayment {
  const PaddyPayment({
    required this.id,
    required this.saleId,
    required this.customer,
    required this.amountPaisa,
    required this.createdAt,
  });
  final String id, saleId, customer;
  final int amountPaisa;
  final DateTime createdAt;
  double get amount => amountPaisa / 100;
}

class SupplierPayment {
  const SupplierPayment({
    required this.id,
    required this.supplier,
    required this.amountPaisa,
    required this.createdAt,
  });
  final String id, supplier;
  final int amountPaisa;
  final DateTime createdAt;
  double get amount => amountPaisa / 100;
}

class SupplierAccount {
  const SupplierAccount({
    required this.supplier,
    required this.purchases,
    required this.paid,
  });
  final String supplier;
  final double purchases, paid;
  double get balance => purchases - paid;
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
      version: 3,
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

  Future<void> _createPaymentTables(Database db) async {
    await db.execute('''
      CREATE TABLE sale_payments (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        sale_id TEXT NOT NULL REFERENCES sales(id),
        customer TEXT NOT NULL,
        amount_paisa INTEGER NOT NULL CHECK (amount_paisa > 0),
        created_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
          CHECK (sync_status IN ('pending', 'synced', 'failed'))
      )
    ''');
    await db.execute(
      'CREATE INDEX sale_payments_sale ON sale_payments(workspace_id, sale_id, created_at)',
    );
    await db.execute('''
      CREATE TABLE supplier_payments (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        supplier TEXT NOT NULL,
        amount_paisa INTEGER NOT NULL CHECK (amount_paisa > 0),
        created_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
          CHECK (sync_status IN ('pending', 'synced', 'failed'))
      )
    ''');
    await db.execute(
      'CREATE INDEX supplier_payments_name ON supplier_payments(workspace_id, supplier, created_at)',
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
      final initialPayment = (paid * 100).round();
      if (initialPayment > 0) {
        await txn.insert('sale_payments', {
          'id': id + '-initial-payment',
          'workspace_id': workspaceId,
          'sale_id': id,
          'customer': customer.trim(),
          'amount_paisa': initialPayment,
          'created_at': createdAt.toUtc().toIso8601String(),
          'sync_status': 'pending',
        });
      }
    });
  }

  Future<void> receiveCustomerPayment({
    required String id,
    required String workspaceId,
    required String saleId,
    required double amount,
    required DateTime createdAt,
  }) async {
    final paisa = (amount * 100).round();
    if (paisa <= 0) throw ArgumentError('Payment zero se zyada honi chahiye.');
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'sales',
        columns: ['customer', 'total_paisa', 'paid_paisa'],
        where: 'id = ? AND workspace_id = ?',
        whereArgs: [saleId, workspaceId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Sale record nahi mila.');
      final row = rows.single;
      final total = (row['total_paisa']! as num).toInt();
      final paid = (row['paid_paisa']! as num).toInt();
      if (paisa > total - paid) {
        throw StateError('Payment baqaya raqam se zyada nahi ho sakti.');
      }
      await txn.insert('sale_payments', {
        'id': id,
        'workspace_id': workspaceId,
        'sale_id': saleId,
        'customer': row['customer'],
        'amount_paisa': paisa,
        'created_at': createdAt.toUtc().toIso8601String(),
        'sync_status': 'pending',
      });
      await txn.update(
        'sales',
        {'paid_paisa': paid + paisa},
        where: 'id = ? AND workspace_id = ?',
        whereArgs: [saleId, workspaceId],
      );
    });
  }

  Future<List<PaddyPayment>> paymentsForSale(
    String workspaceId,
    String saleId,
  ) async {
    final db = await database;
    final rows = await db.query(
      'sale_payments',
      where: 'workspace_id = ? AND sale_id = ?',
      whereArgs: [workspaceId, saleId],
      orderBy: 'created_at DESC',
    );
    return rows.map((row) => PaddyPayment(
      id: row['id']! as String,
      saleId: row['sale_id']! as String,
      customer: row['customer']! as String,
      amountPaisa: (row['amount_paisa']! as num).toInt(),
      createdAt: DateTime.parse(row['created_at']! as String),
    )).toList(growable: false);
  }

  Future<void> addSupplierPayment({
    required String id,
    required String workspaceId,
    required String supplier,
    required double amount,
    required DateTime createdAt,
  }) async {
    final paisa = (amount * 100).round();
    if (paisa <= 0) throw ArgumentError('Payment zero se zyada honi chahiye.');
    final db = await database;
    await db.transaction((txn) async {
      final purchases = await txn.rawQuery(
        'SELECT COALESCE(SUM(total_paisa), 0) AS amount FROM purchases '
        'WHERE workspace_id = ? AND lower(trim(supplier)) = lower(trim(?))',
        [workspaceId, supplier.trim()],
      );
      final payments = await txn.rawQuery(
        'SELECT COALESCE(SUM(amount_paisa), 0) AS amount FROM supplier_payments '
        'WHERE workspace_id = ? AND lower(trim(supplier)) = lower(trim(?))',
        [workspaceId, supplier.trim()],
      );
      final outstanding =
          (purchases.single['amount']! as num).toInt() -
          (payments.single['amount']! as num).toInt();
      if (paisa > outstanding) {
        throw StateError('Payment supplier ke baqaya se zyada nahi ho sakti.');
      }
      await txn.insert('supplier_payments', {
        'id': id,
        'workspace_id': workspaceId,
        'supplier': supplier.trim(),
        'amount_paisa': paisa,
        'created_at': createdAt.toUtc().toIso8601String(),
        'sync_status': 'pending',
      });
    });
  }

  Future<List<SupplierAccount>> supplierAccounts(String workspaceId) async {
    final db = await database;
    final purchases = await db.rawQuery(
      'SELECT supplier, SUM(total_paisa) AS amount FROM purchases '
      'WHERE workspace_id = ? GROUP BY lower(trim(supplier))',
      [workspaceId],
    );
    final payments = await db.rawQuery(
      'SELECT supplier, SUM(amount_paisa) AS amount FROM supplier_payments '
      'WHERE workspace_id = ? GROUP BY lower(trim(supplier))',
      [workspaceId],
    );
    final accounts = <String, Map<String, Object>>{};
    for (final row in purchases) {
      final name = row['supplier']! as String;
      accounts[name.toLowerCase().trim()] = {
        'name': name,
        'purchases': (row['amount']! as num).toInt(),
        'paid': 0,
      };
    }
    for (final row in payments) {
      final name = (row['supplier']! as String).toLowerCase().trim();
      final account = accounts[name];
      if (account != null) {
        account['paid'] = (row['amount']! as num).toInt();
      }
    }
    return accounts.values.map((row) => SupplierAccount(
      supplier: row['name']! as String,
      purchases: (row['purchases']! as int) / 100,
      paid: (row['paid']! as int) / 100,
    )).toList(growable: false);
  }

  Future<List<SupplierPayment>> supplierPaymentHistory(
    String workspaceId,
    String supplier,
  ) async {
    final db = await database;
    final rows = await db.query(
      'supplier_payments',
      where: 'workspace_id = ? AND lower(trim(supplier)) = lower(trim(?))',
      whereArgs: [workspaceId, supplier],
      orderBy: 'created_at DESC',
    );
    return rows.map((row) => SupplierPayment(
      id: row['id']! as String,
      supplier: row['supplier']! as String,
      amountPaisa: (row['amount_paisa']! as num).toInt(),
      createdAt: DateTime.parse(row['created_at']! as String),
    )).toList(growable: false);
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
