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

class FarmPlot {
  const FarmPlot({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.area,
    required this.areaUnit,
    required this.location,
    required this.createdAt,
  });
  final String id, workspaceId, name, areaUnit, location;
  final double area;
  final DateTime createdAt;
  factory FarmPlot.fromMap(Map<String, Object?> row) => FarmPlot(
    id: row['id']! as String,
    workspaceId: row['workspace_id']! as String,
    name: row['name']! as String,
    area: (row['area']! as num).toDouble(),
    areaUnit: row['area_unit']! as String,
    location: row['location']! as String,
    createdAt: DateTime.parse(row['created_at']! as String),
  );
}

class CropSeason {
  const CropSeason({
    required this.id,
    required this.workspaceId,
    required this.plotId,
    required this.plotName,
    required this.crop,
    required this.variety,
    required this.season,
    required this.sowingDate,
    required this.expectedHarvestDate,
    required this.status,
    required this.notes,
  });
  final String id,
      workspaceId,
      plotId,
      plotName,
      crop,
      variety,
      season,
      status,
      notes;
  final DateTime sowingDate;
  final DateTime? expectedHarvestDate;
  factory CropSeason.fromMap(Map<String, Object?> row) => CropSeason(
    id: row['id']! as String,
    workspaceId: row['workspace_id']! as String,
    plotId: row['plot_id']! as String,
    plotName: row['plot_name']! as String,
    crop: row['crop']! as String,
    variety: row['variety']! as String,
    season: row['season']! as String,
    sowingDate: DateTime.parse(row['sowing_date']! as String),
    expectedHarvestDate: row['expected_harvest_date'] == null
        ? null
        : DateTime.parse(row['expected_harvest_date']! as String),
    status: row['status']! as String,
    notes: row['notes']! as String,
  );
}

class FarmExpense {
  const FarmExpense({
    required this.id,
    required this.workspaceId,
    required this.plotId,
    required this.cropSeasonId,
    required this.category,
    required this.description,
    required this.amountPaisa,
    required this.expenseDate,
  });
  final String id, workspaceId, plotId, cropSeasonId, category, description;
  final int amountPaisa;
  final DateTime expenseDate;
  double get amount => amountPaisa / 100;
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
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      version: 11,
      onCreate: (db, version) async {
        await _createPurchases(db);
        await _createSales(db);
        await _createPaymentTables(db);
        await _createFarmTables(db);
        await _createFarmActivityTable(db);
        await _createFarmSaleTable(db);
        await _createFarmSalePaymentTable(db);
        await _createFarmInventoryTable(db);
        await _createFarmTaskTable(db);
        await _createFarmYieldTable(db);
        await _upgradeFarmInventoryCropLink(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createSales(db);
        if (oldVersion < 3) await _createPaymentTables(db);
        if (oldVersion < 4) {
          await _createPaymentTables(db);
          await _createFarmTables(db);
          await db.execute('''
            INSERT INTO sale_payments
              (id, workspace_id, sale_id, customer, amount_paisa, created_at, sync_status)
            SELECT id || '-legacy-payment', workspace_id, id, customer,
              paid_paisa, created_at, 'pending'
            FROM sales WHERE paid_paisa > 0
              AND NOT EXISTS (SELECT 1 FROM sale_payments p WHERE p.sale_id = sales.id)
          ''');
        }
        if (oldVersion < 5) await _createFarmActivityTable(db);
        if (oldVersion < 6) await _createFarmSaleTable(db);
        if (oldVersion < 7) {
          await _createFarmSalePaymentTable(db);
          await db.execute('''
            INSERT INTO farm_crop_sale_payments
              (id, workspace_id, crop_sale_id, buyer, amount_paisa, paid_at, sync_status)
            SELECT id || '-initial-payment', workspace_id, id, buyer, paid_paisa,
              sold_at, 'pending'
            FROM farm_crop_sales WHERE paid_paisa > 0
          ''');
        }
        if (oldVersion < 8) await _createFarmInventoryTable(db);
        if (oldVersion < 9) await _createFarmTaskTable(db);
        if (oldVersion < 10) await _createFarmYieldTable(db);
        if (oldVersion < 11) await _upgradeFarmInventoryCropLink(db);
      },
    );
    return _database!;
  }

  Future<void> _createFarmInventoryTable(Database db) async {
    await db.execute('''
      CREATE TABLE farm_inventory_events (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        item_name TEXT NOT NULL,
        category TEXT NOT NULL CHECK (category IN ('Seed', 'Fertilizer', 'Spray', 'Other')),
        movement TEXT NOT NULL CHECK (movement IN ('in', 'out')),
        quantity REAL NOT NULL CHECK (quantity > 0),
        unit TEXT NOT NULL,
        unit_cost_paisa INTEGER NOT NULL DEFAULT 0 CHECK (unit_cost_paisa >= 0),
        event_date TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_inventory_workspace_item ON farm_inventory_events(workspace_id, item_name, event_date DESC)',
    );
  }

  Future<List<Map<String, Object?>>> farmInventory(String workspaceId) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT item_name, category, unit,
        SUM(CASE WHEN movement = 'in' THEN quantity ELSE -quantity END) AS available,
        SUM(CASE WHEN movement = 'in' THEN quantity ELSE 0 END) AS total_in,
        SUM(CASE WHEN movement = 'out' THEN quantity ELSE 0 END) AS total_out
      FROM farm_inventory_events
      WHERE workspace_id = ?
      GROUP BY lower(trim(item_name)), category, unit
      ORDER BY category, item_name COLLATE NOCASE
    ''',
      [workspaceId],
    );
  }

  Future<List<Map<String, Object?>>> farmInventoryHistory(
    String workspaceId,
  ) async {
    final db = await database;
    return db.query(
      'farm_inventory_events',
      where: 'workspace_id = ?',
      whereArgs: [workspaceId],
      orderBy: 'event_date DESC',
    );
  }

  Future<void> addFarmInventoryMovement({
    required String id,
    required String workspaceId,
    required String itemName,
    required String category,
    required String movement,
    required double quantity,
    required String unit,
    required double unitCost,
    required DateTime eventDate,
    required String notes,
    String cropSeasonId = '',
  }) async {
    final name = itemName.trim();
    if (name.isEmpty ||
        !quantity.isFinite ||
        quantity <= 0 ||
        !unitCost.isFinite ||
        unitCost < 0 ||
        !['Seed', 'Fertilizer', 'Spray', 'Other'].contains(category) ||
        !['in', 'out'].contains(movement) ||
        unit.trim().isEmpty) {
      throw ArgumentError('Inventory ki maloomat durust nahi.');
    }
    if (movement == 'out' && category != 'Other' && cropSeasonId.isEmpty) {
      throw ArgumentError('Istemaal ko fasal ke saath link karein.');
    }
    final db = await database;
    await db.transaction((txn) async {
      if (cropSeasonId.isNotEmpty) {
        final crops = await txn.query(
          'crop_seasons',
          columns: ['id'],
          where: 'id = ? AND workspace_id = ?',
          whereArgs: [cropSeasonId, workspaceId],
          limit: 1,
        );
        if (crops.isEmpty) throw StateError('Is workspace ki fasal nahi mili.');
      }
      var effectiveUnitCost = unitCost;
      if (movement == 'out') {
        final rows = await txn.rawQuery(
          '''
          SELECT COALESCE(SUM(CASE WHEN movement = 'in' THEN quantity ELSE -quantity END), 0) AS available,
            COALESCE(SUM(CASE WHEN movement = 'in' THEN quantity * unit_cost_paisa ELSE 0 END), 0) AS purchase_value,
            COALESCE(SUM(CASE WHEN movement = 'in' THEN quantity ELSE 0 END), 0) AS purchased_quantity
          FROM farm_inventory_events
          WHERE workspace_id = ? AND lower(trim(item_name)) = lower(trim(?)) AND unit = ?
        ''',
          [workspaceId, name, unit],
        );
        final available = (rows.single['available'] as num).toDouble();
        if (quantity > available + 0.0000001) {
          throw StateError('Stock kam hai. Available: $available $unit');
        }
        if (effectiveUnitCost == 0) {
          final bought = (rows.single['purchased_quantity'] as num).toDouble();
          if (bought > 0) {
            effectiveUnitCost =
                (rows.single['purchase_value'] as num).toDouble() /
                bought /
                100;
          }
        }
      }
      final costPaisa = (quantity * effectiveUnitCost * 100).round();
      await txn.insert('farm_inventory_events', {
        'id': id,
        'workspace_id': workspaceId,
        'item_name': name,
        'category': category,
        'movement': movement,
        'quantity': quantity,
        'unit': unit,
        'unit_cost_paisa': (effectiveUnitCost * 100).round(),
        'event_date': eventDate.toUtc().toIso8601String(),
        'notes': notes.trim(),
        'crop_season_id': cropSeasonId.isEmpty ? null : cropSeasonId,
      }, conflictAlgorithm: ConflictAlgorithm.abort);
      if (movement == 'out' &&
          cropSeasonId.isNotEmpty &&
          ['Seed', 'Fertilizer', 'Spray'].contains(category)) {
        await txn.insert('farm_activities', {
          'id': '$id-usage',
          'workspace_id': workspaceId,
          'crop_season_id': cropSeasonId,
          'kind': 'input',
          'title': '$name istemal',
          'quantity': quantity,
          'unit': unit,
          'cost_paisa': costPaisa,
          'notes': notes.trim().isEmpty
              ? 'Inventory se $category istemal'
              : notes.trim(),
          'happened_at': eventDate.toUtc().toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.abort);
      }
    });
  }

  Future<void> _upgradeFarmInventoryCropLink(Database db) async {
    await db.execute(
      'ALTER TABLE farm_inventory_events ADD COLUMN crop_season_id TEXT',
    );
    await db.execute(
      'CREATE INDEX farm_inventory_crop_usage ON farm_inventory_events(workspace_id, crop_season_id, event_date DESC)',
    );
  }

  Future<void> _createFarmYieldTable(Database db) async {
    await db.execute('''
      CREATE TABLE farm_yield_records (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        crop_season_id TEXT NOT NULL,
        quantity REAL NOT NULL CHECK (quantity > 0),
        unit TEXT NOT NULL CHECK (unit IN ('Maund', 'Kg', 'Bora')),
        quality TEXT NOT NULL DEFAULT '',
        harvested_at TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_yield_workspace_crop ON farm_yield_records(workspace_id, crop_season_id, harvested_at DESC)',
    );
  }

  Future<void> addFarmYield({
    required String id,
    required String workspaceId,
    required String cropSeasonId,
    required double quantity,
    required String unit,
    required String quality,
    required DateTime harvestedAt,
    required String notes,
  }) async {
    if (!quantity.isFinite ||
        quantity <= 0 ||
        !['Maund', 'Kg', 'Bora'].contains(unit)) {
      throw ArgumentError('Paidawar ki quantity ya unit durust nahi.');
    }
    final db = await database;
    await db.transaction((txn) async {
      final crop = await txn.query(
        'crop_seasons',
        columns: ['id'],
        where: 'id = ? AND workspace_id = ?',
        whereArgs: [cropSeasonId, workspaceId],
        limit: 1,
      );
      if (crop.isEmpty) throw StateError('Is workspace ki fasal nahi mili.');
      await txn.insert('farm_yield_records', {
        'id': id,
        'workspace_id': workspaceId,
        'crop_season_id': cropSeasonId,
        'quantity': quantity,
        'unit': unit,
        'quality': quality.trim(),
        'harvested_at': harvestedAt.toUtc().toIso8601String(),
        'notes': notes.trim(),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.abort);
    });
  }

  Future<List<Map<String, Object?>>> farmYieldRecords(
    String workspaceId,
  ) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT y.*, c.crop, c.plot_name, c.season, p.area, p.area_unit
      FROM farm_yield_records y
      JOIN crop_seasons c ON c.id = y.crop_season_id AND c.workspace_id = y.workspace_id
      JOIN farm_plots p ON p.id = c.plot_id AND p.workspace_id = c.workspace_id
      WHERE y.workspace_id = ?
      ORDER BY y.harvested_at DESC
    ''',
      [workspaceId],
    );
  }

  Future<List<Map<String, Object?>>> farmYieldSummary(
    String workspaceId,
  ) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT c.id AS crop_season_id, c.crop, c.plot_name, c.season,
        p.area, p.area_unit, y.unit,
        SUM(y.quantity) AS total_yield,
        SUM(y.quantity) / p.area AS yield_per_area,
        COUNT(y.id) AS harvest_count,
        COALESCE((SELECT SUM(e.amount_paisa) FROM farm_expenses e
          WHERE e.workspace_id = c.workspace_id AND e.crop_season_id = c.id), 0)
        + COALESCE((SELECT SUM(a.cost_paisa) FROM farm_activities a
          WHERE a.workspace_id = c.workspace_id AND a.crop_season_id = c.id), 0)
        AS total_cost_paisa,
        (COALESCE((SELECT SUM(e.amount_paisa) FROM farm_expenses e
          WHERE e.workspace_id = c.workspace_id AND e.crop_season_id = c.id), 0)
        + COALESCE((SELECT SUM(a.cost_paisa) FROM farm_activities a
          WHERE a.workspace_id = c.workspace_id AND a.crop_season_id = c.id), 0))
        / p.area AS cost_per_area_paisa
      FROM crop_seasons c
      JOIN farm_plots p ON p.id = c.plot_id AND p.workspace_id = c.workspace_id
      LEFT JOIN farm_yield_records y ON y.crop_season_id = c.id AND y.workspace_id = c.workspace_id
      WHERE c.workspace_id = ?
      GROUP BY c.id, c.crop, c.plot_name, c.season, p.area, p.area_unit, y.unit
      ORDER BY c.sowing_date DESC
    ''',
      [workspaceId],
    );
  }

  Future<void> _createFarmTaskTable(Database db) async {
    await db.execute('''
      CREATE TABLE farm_tasks (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        crop_season_id TEXT,
        title TEXT NOT NULL,
        task_type TEXT NOT NULL CHECK (task_type IN ('Irrigation', 'Fertilizer', 'Spray', 'Weeding', 'Harvest', 'Other')),
        due_at TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'done', 'cancelled')),
        created_at TEXT NOT NULL,
        completed_at TEXT
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_tasks_workspace_due ON farm_tasks(workspace_id, status, due_at)',
    );
  }

  Future<List<Map<String, Object?>>> farmTasks(String workspaceId) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT t.*, c.crop AS crop_name, p.name AS plot_name
      FROM farm_tasks t
      LEFT JOIN crop_seasons c ON c.id = t.crop_season_id AND c.workspace_id = t.workspace_id
      LEFT JOIN farm_plots p ON p.id = c.plot_id AND p.workspace_id = c.workspace_id
      WHERE t.workspace_id = ?
      ORDER BY CASE t.status WHEN 'pending' THEN 0 ELSE 1 END, t.due_at ASC
    ''',
      [workspaceId],
    );
  }

  Future<void> addFarmTask({
    required String id,
    required String workspaceId,
    required String cropSeasonId,
    required String title,
    required String taskType,
    required DateTime dueAt,
    required String notes,
  }) async {
    if (title.trim().isEmpty ||
        ![
          'Irrigation',
          'Fertilizer',
          'Spray',
          'Weeding',
          'Harvest',
          'Other',
        ].contains(taskType)) {
      throw ArgumentError('Task ki maloomat durust nahi.');
    }
    final db = await database;
    if (cropSeasonId.isNotEmpty) {
      final crop = await db.query(
        'crop_seasons',
        columns: ['id'],
        where: 'id = ? AND workspace_id = ?',
        whereArgs: [cropSeasonId, workspaceId],
        limit: 1,
      );
      if (crop.isEmpty) throw StateError('Selected fasal nahi mili.');
    }
    await db.insert('farm_tasks', {
      'id': id,
      'workspace_id': workspaceId,
      'crop_season_id': cropSeasonId.isEmpty ? null : cropSeasonId,
      'title': title.trim(),
      'task_type': taskType,
      'due_at': dueAt.toUtc().toIso8601String(),
      'notes': notes.trim(),
      'status': 'pending',
      'created_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<void> updateFarmTaskStatus({
    required String workspaceId,
    required String taskId,
    required String status,
  }) async {
    if (!['pending', 'done', 'cancelled'].contains(status)) {
      throw ArgumentError('Task status durust nahi.');
    }
    final db = await database;
    await db.update(
      'farm_tasks',
      {
        'status': status,
        'completed_at': status == 'done'
            ? DateTime.now().toUtc().toIso8601String()
            : null,
      },
      where: 'id = ? AND workspace_id = ?',
      whereArgs: [taskId, workspaceId],
    );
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
      CREATE TABLE IF NOT EXISTS sale_payments (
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
      'CREATE INDEX IF NOT EXISTS sale_payments_sale ON sale_payments(workspace_id, sale_id, created_at)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS supplier_payments (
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
      'CREATE INDEX IF NOT EXISTS supplier_payments_name ON supplier_payments(workspace_id, supplier, created_at)',
    );
  }

  Future<void> _createFarmActivityTable(Database db) async {
    await db.execute('''
      CREATE TABLE farm_activities (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        crop_season_id TEXT NOT NULL REFERENCES crop_seasons(id),
        kind TEXT NOT NULL CHECK (kind IN ('irrigation', 'input', 'harvest')),
        title TEXT NOT NULL,
        quantity REAL,
        unit TEXT NOT NULL DEFAULT '',
        cost_paisa INTEGER NOT NULL DEFAULT 0 CHECK (cost_paisa >= 0),
        notes TEXT NOT NULL DEFAULT '',
        happened_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_activities_workspace_date ON farm_activities(workspace_id, happened_at DESC)',
    );
  }

  Future<void> _createFarmSaleTable(Database db) async {
    await db.execute('''
      CREATE TABLE farm_crop_sales (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        crop_season_id TEXT NOT NULL REFERENCES crop_seasons(id),
        buyer TEXT NOT NULL,
        quantity REAL NOT NULL CHECK (quantity > 0),
        unit TEXT NOT NULL CHECK (unit IN ('Maund', 'Kg', 'Bora')),
        rate_paisa INTEGER NOT NULL CHECK (rate_paisa >= 0),
        total_paisa INTEGER NOT NULL CHECK (total_paisa >= 0),
        paid_paisa INTEGER NOT NULL CHECK (paid_paisa >= 0 AND paid_paisa <= total_paisa),
        sold_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
          CHECK (sync_status IN ('pending', 'synced', 'failed'))
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_crop_sales_workspace_date ON farm_crop_sales(workspace_id, sold_at DESC)',
    );
  }

  Future<void> _createFarmSalePaymentTable(Database db) async {
    await db.execute('''
      CREATE TABLE farm_crop_sale_payments (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        crop_sale_id TEXT NOT NULL REFERENCES farm_crop_sales(id),
        buyer TEXT NOT NULL,
        amount_paisa INTEGER NOT NULL CHECK (amount_paisa > 0),
        paid_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
          CHECK (sync_status IN ('pending', 'synced', 'failed'))
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_crop_sale_payments_sale ON farm_crop_sale_payments(workspace_id, crop_sale_id, paid_at DESC)',
    );
  }

  Future<void> _createFarmTables(Database db) async {
    await db.execute('''
      CREATE TABLE farm_plots (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        name TEXT NOT NULL,
        area REAL NOT NULL CHECK (area > 0),
        area_unit TEXT NOT NULL CHECK (area_unit IN ('Acre', 'Hectare')),
        location TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_plots_workspace ON farm_plots(workspace_id, name)',
    );
    await db.execute('''
      CREATE TABLE crop_seasons (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        plot_id TEXT NOT NULL REFERENCES farm_plots(id),
        plot_name TEXT NOT NULL,
        crop TEXT NOT NULL,
        variety TEXT NOT NULL DEFAULT '',
        season TEXT NOT NULL,
        sowing_date TEXT NOT NULL,
        expected_harvest_date TEXT,
        status TEXT NOT NULL CHECK (status IN ('planned', 'active', 'harvested')),
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute(
      'CREATE INDEX crop_seasons_workspace ON crop_seasons(workspace_id, sowing_date DESC)',
    );
    await db.execute('''
      CREATE TABLE farm_expenses (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL,
        plot_id TEXT NOT NULL REFERENCES farm_plots(id),
        crop_season_id TEXT REFERENCES crop_seasons(id),
        category TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        amount_paisa INTEGER NOT NULL CHECK (amount_paisa > 0),
        expense_date TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_expenses_workspace ON farm_expenses(workspace_id, expense_date DESC)',
    );
  }

  Future<void> addFarmCropSale({
    required String id,
    required String workspaceId,
    required String cropSeasonId,
    required String buyer,
    required double quantity,
    required String unit,
    required double rate,
    required double paid,
    required DateTime soldAt,
  }) async {
    if (buyer.trim().isEmpty) throw ArgumentError('Buyer ka naam zaroori hai.');
    if (!quantity.isFinite ||
        quantity <= 0 ||
        !rate.isFinite ||
        rate < 0 ||
        !paid.isFinite ||
        paid < 0) {
      throw ArgumentError('Quantity, rate ya payment durust nahi.');
    }
    final totalPaisa = (quantity * rate * 100).round();
    final paidPaisa = (paid * 100).round();
    if (paidPaisa > totalPaisa) {
      throw ArgumentError('Wasooli sale ki raqam se zyada nahi ho sakti.');
    }
    final db = await database;
    await db.transaction((txn) async {
      final crops = await txn.query(
        'crop_seasons',
        columns: ['id'],
        where: 'id = ? AND workspace_id = ?',
        whereArgs: [cropSeasonId, workspaceId],
        limit: 1,
      );
      if (crops.isEmpty) throw StateError('Is workspace ki fasal nahi mili.');
      await txn.insert('farm_crop_sales', {
        'id': id,
        'workspace_id': workspaceId,
        'crop_season_id': cropSeasonId,
        'buyer': buyer.trim(),
        'quantity': quantity,
        'unit': unit,
        'rate_paisa': (rate * 100).round(),
        'total_paisa': totalPaisa,
        'paid_paisa': paidPaisa,
        'sold_at': soldAt.toUtc().toIso8601String(),
        'sync_status': 'pending',
      }, conflictAlgorithm: ConflictAlgorithm.abort);
      if (paidPaisa > 0) {
        await txn.insert('farm_crop_sale_payments', {
          'id': id + '-initial-payment',
          'workspace_id': workspaceId,
          'crop_sale_id': id,
          'buyer': buyer.trim(),
          'amount_paisa': paidPaisa,
          'paid_at': soldAt.toUtc().toIso8601String(),
          'sync_status': 'pending',
        }, conflictAlgorithm: ConflictAlgorithm.abort);
      }
    });
  }

  Future<void> receiveFarmCropSalePayment({
    required String id,
    required String workspaceId,
    required String cropSaleId,
    required double amount,
    required DateTime paidAt,
  }) async {
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('Wasooli zero se zyada honi chahiye.');
    }
    final paisa = (amount * 100).round();
    if (paisa <= 0) throw ArgumentError('Wasooli raqam durust nahi.');
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'farm_crop_sales',
        columns: ['buyer', 'total_paisa', 'paid_paisa'],
        where: 'id = ? AND workspace_id = ?',
        whereArgs: [cropSaleId, workspaceId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Fasal sale ka record nahi mila.');
      final row = rows.single;
      final total = (row['total_paisa']! as num).toInt();
      final paid = (row['paid_paisa']! as num).toInt();
      if (paisa > total - paid) {
        throw StateError('Wasooli baqi raqam se zyada nahi ho sakti.');
      }
      await txn.insert('farm_crop_sale_payments', {
        'id': id,
        'workspace_id': workspaceId,
        'crop_sale_id': cropSaleId,
        'buyer': row['buyer'],
        'amount_paisa': paisa,
        'paid_at': paidAt.toUtc().toIso8601String(),
        'sync_status': 'pending',
      }, conflictAlgorithm: ConflictAlgorithm.abort);
      await txn.update(
        'farm_crop_sales',
        {'paid_paisa': paid + paisa},
        where: 'id = ? AND workspace_id = ?',
        whereArgs: [cropSaleId, workspaceId],
      );
    });
  }

  Future<List<Map<String, Object?>>> farmCropSalePaymentHistory(
    String workspaceId,
    String cropSaleId,
  ) async {
    final db = await database;
    return db.query(
      'farm_crop_sale_payments',
      where: 'workspace_id = ? AND crop_sale_id = ?',
      whereArgs: [workspaceId, cropSaleId],
      orderBy: 'paid_at DESC',
    );
  }

  Future<List<Map<String, Object?>>> farmCropReceivables(
    String workspaceId,
  ) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT s.id AS sale_id, s.buyer, s.quantity, s.unit, s.total_paisa,
        s.paid_paisa, s.total_paisa - s.paid_paisa AS due_paisa,
        s.sold_at, c.crop, c.plot_name, c.season
      FROM farm_crop_sales s
      JOIN crop_seasons c ON c.id = s.crop_season_id
      WHERE s.workspace_id = ? AND s.total_paisa > s.paid_paisa
      ORDER BY s.sold_at ASC
    ''',
      [workspaceId],
    );
  }

  Future<List<Map<String, Object?>>> farmCropSales(String workspaceId) async {
    final db = await database;
    return db.rawQuery(
      'SELECT s.*, c.crop, c.plot_name, c.season FROM farm_crop_sales s '
      'JOIN crop_seasons c ON c.id = s.crop_season_id '
      'WHERE s.workspace_id = ? ORDER BY s.sold_at DESC',
      [workspaceId],
    );
  }

  Future<List<Map<String, Object?>>> farmSeasonProfit(
    String workspaceId,
  ) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT c.id AS crop_id, c.crop, c.plot_name, c.season, c.sowing_date,
        COALESCE((SELECT SUM(s.total_paisa) FROM farm_crop_sales s
          WHERE s.workspace_id = c.workspace_id AND s.crop_season_id = c.id), 0)
          AS sales_paisa,
        COALESCE((SELECT SUM(e.amount_paisa) FROM farm_expenses e
          WHERE e.workspace_id = c.workspace_id AND e.crop_season_id = c.id), 0)
          + COALESCE((SELECT SUM(a.cost_paisa) FROM farm_activities a
          WHERE a.workspace_id = c.workspace_id AND a.crop_season_id = c.id), 0)
          AS expense_paisa,
        COALESCE((SELECT SUM(s.total_paisa - s.paid_paisa) FROM farm_crop_sales s
          WHERE s.workspace_id = c.workspace_id AND s.crop_season_id = c.id), 0)
          AS receivable_paisa
      FROM crop_seasons c
      WHERE c.workspace_id = ?
      ORDER BY c.sowing_date DESC
    ''',
      [workspaceId],
    );
  }

  Future<void> addFarmActivity({
    required String id,
    required String workspaceId,
    required String cropSeasonId,
    required String kind,
    required String title,
    double? quantity,
    String unit = '',
    double cost = 0,
    String notes = '',
    required DateTime happenedAt,
  }) async {
    if (!['irrigation', 'input', 'harvest'].contains(kind)) {
      throw ArgumentError('Activity ki qisam durust nahi.');
    }
    if (title.trim().isEmpty)
      throw ArgumentError('Tafseel likhna zaroori hai.');
    if (quantity != null && (!quantity.isFinite || quantity <= 0)) {
      throw ArgumentError('Quantity zero se zyada honi chahiye.');
    }
    if (!cost.isFinite || cost < 0) throw ArgumentError('Kharcha durust nahi.');
    final db = await database;
    final crop = await db.query(
      'crop_seasons',
      columns: ['id'],
      where: 'id = ? AND workspace_id = ?',
      whereArgs: [cropSeasonId, workspaceId],
      limit: 1,
    );
    if (crop.isEmpty) throw StateError('Is workspace ki fasal nahi mili.');
    await db.insert('farm_activities', {
      'id': id,
      'workspace_id': workspaceId,
      'crop_season_id': cropSeasonId,
      'kind': kind,
      'title': title.trim(),
      'quantity': quantity,
      'unit': unit,
      'cost_paisa': (cost * 100).round(),
      'notes': notes.trim(),
      'happened_at': happenedAt.toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<List<Map<String, Object?>>> farmActivities(String workspaceId) async {
    final db = await database;
    return db.rawQuery(
      'SELECT a.*, c.crop, c.plot_name FROM farm_activities a '
      'JOIN crop_seasons c ON c.id = a.crop_season_id '
      'WHERE a.workspace_id = ? ORDER BY a.happened_at DESC',
      [workspaceId],
    );
  }

  Future<void> addFarmPlot({
    required String id,
    required String workspaceId,
    required String name,
    required double area,
    required String areaUnit,
    required String location,
    required DateTime createdAt,
  }) async {
    if (name.trim().isEmpty || !area.isFinite || area <= 0) {
      throw ArgumentError('Khet ka naam aur sahi area zaroori hai.');
    }
    final db = await database;
    await db.insert('farm_plots', {
      'id': id,
      'workspace_id': workspaceId,
      'name': name.trim(),
      'area': area,
      'area_unit': areaUnit,
      'location': location.trim(),
      'created_at': createdAt.toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<List<FarmPlot>> farmPlots(String workspaceId) async {
    final db = await database;
    final rows = await db.query(
      'farm_plots',
      where: 'workspace_id = ?',
      whereArgs: [workspaceId],
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(FarmPlot.fromMap).toList(growable: false);
  }

  Future<void> addCropSeason({
    required String id,
    required String workspaceId,
    required String plotId,
    required String crop,
    required String variety,
    required String season,
    required DateTime sowingDate,
    DateTime? expectedHarvestDate,
    required String notes,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final plots = await txn.query(
        'farm_plots',
        columns: ['name'],
        where: 'id = ? AND workspace_id = ?',
        whereArgs: [plotId, workspaceId],
        limit: 1,
      );
      if (plots.isEmpty) throw StateError('Khet ka record nahi mila.');
      if (crop.trim().isEmpty)
        throw ArgumentError('Fasal ka naam zaroori hai.');
      await txn.insert('crop_seasons', {
        'id': id,
        'workspace_id': workspaceId,
        'plot_id': plotId,
        'plot_name': plots.single['name'],
        'crop': crop.trim(),
        'variety': variety.trim(),
        'season': season,
        'sowing_date': sowingDate.toUtc().toIso8601String(),
        'expected_harvest_date': expectedHarvestDate?.toUtc().toIso8601String(),
        'status': 'active',
        'notes': notes.trim(),
      });
    });
  }

  Future<List<CropSeason>> cropSeasons(String workspaceId) async {
    final db = await database;
    final rows = await db.query(
      'crop_seasons',
      where: 'workspace_id = ?',
      whereArgs: [workspaceId],
      orderBy: 'sowing_date DESC',
    );
    return rows.map(CropSeason.fromMap).toList(growable: false);
  }

  Future<void> updateCropStatus({
    required String workspaceId,
    required String cropSeasonId,
    required String status,
  }) async {
    if (!['planned', 'active', 'harvested'].contains(status)) {
      throw ArgumentError('Crop status durust nahi.');
    }
    final db = await database;
    final changed = await db.update(
      'crop_seasons',
      {'status': status},
      where: 'id = ? AND workspace_id = ?',
      whereArgs: [cropSeasonId, workspaceId],
    );
    if (changed != 1) throw StateError('Crop record nahi mila.');
  }

  Future<void> addFarmExpense({
    required String id,
    required String workspaceId,
    required String plotId,
    String? cropSeasonId,
    required String category,
    required String description,
    required double amount,
    required DateTime expenseDate,
  }) async {
    final paisa = (amount * 100).round();
    if (paisa <= 0) throw ArgumentError('Kharcha zero se zyada hona chahiye.');
    final db = await database;
    await db.transaction((txn) async {
      final plots = await txn.query(
        'farm_plots',
        columns: ['id'],
        where: 'id = ? AND workspace_id = ?',
        whereArgs: [plotId, workspaceId],
        limit: 1,
      );
      if (plots.isEmpty) throw StateError('Khet ka record nahi mila.');
      if (cropSeasonId != null) {
        final crops = await txn.query(
          'crop_seasons',
          columns: ['id'],
          where: 'id = ? AND plot_id = ? AND workspace_id = ?',
          whereArgs: [cropSeasonId, plotId, workspaceId],
          limit: 1,
        );
        if (crops.isEmpty)
          throw StateError('Is khet ki fasal ka record nahi mila.');
      }
      await txn.insert('farm_expenses', {
        'id': id,
        'workspace_id': workspaceId,
        'plot_id': plotId,
        'crop_season_id': cropSeasonId,
        'category': category,
        'description': description.trim(),
        'amount_paisa': paisa,
        'expense_date': expenseDate.toUtc().toIso8601String(),
      });
    });
  }

  Future<List<FarmExpense>> farmExpenses(String workspaceId) async {
    final db = await database;
    final rows = await db.query(
      'farm_expenses',
      where: 'workspace_id = ?',
      whereArgs: [workspaceId],
      orderBy: 'expense_date DESC',
    );
    return rows
        .map(
          (row) => FarmExpense(
            id: row['id']! as String,
            workspaceId: row['workspace_id']! as String,
            plotId: row['plot_id']! as String,
            cropSeasonId: row['crop_season_id'] as String? ?? '',
            category: row['category']! as String,
            description: row['description']! as String,
            amountPaisa: (row['amount_paisa']! as num).toInt(),
            expenseDate: DateTime.parse(row['expense_date']! as String),
          ),
        )
        .toList(growable: false);
  }

  Future<double> totalFarmExpenses(String workspaceId) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(amount_paisa), 0) AS amount FROM farm_expenses WHERE workspace_id = ?',
      [workspaceId],
    );
    return (rows.single['amount']! as num).toInt() / 100;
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
    return rows
        .map(
          (row) => PaddyPayment(
            id: row['id']! as String,
            saleId: row['sale_id']! as String,
            customer: row['customer']! as String,
            amountPaisa: (row['amount_paisa']! as num).toInt(),
            createdAt: DateTime.parse(row['created_at']! as String),
          ),
        )
        .toList(growable: false);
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
    return accounts.values
        .map(
          (row) => SupplierAccount(
            supplier: row['name']! as String,
            purchases: (row['purchases']! as int) / 100,
            paid: (row['paid']! as int) / 100,
          ),
        )
        .toList(growable: false);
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
    return rows
        .map(
          (row) => SupplierPayment(
            id: row['id']! as String,
            supplier: row['supplier']! as String,
            amountPaisa: (row['amount_paisa']! as num).toInt(),
            createdAt: DateTime.parse(row['created_at']! as String),
          ),
        )
        .toList(growable: false);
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
    return totals.entries
        .map((entry) {
          final parts = entry.key.split('::');
          return PaddyStock(
            variety: parts[0],
            unit: parts[1],
            purchased: entry.value['purchased']!,
            sold: entry.value['sold']!,
          );
        })
        .toList(growable: false);
  }
}
