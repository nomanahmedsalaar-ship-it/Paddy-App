import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

import 'party_record.dart';
import 'purchase_record.dart';
import 'sale_record.dart';
import 'payment_record.dart';
import 'stock_movement_record.dart';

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
        version: 13,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _createPurchaseTable(db);
          await _createPurchaseRecordCorrectionsTable(db);
          await _createQuantityCorrectionsTable(db);
          await _createPartyTables(db);
          await _createSalesTable(db);
          await _createPaymentsTable(db);
          await _createStockMovementsTable(db);
          await _createFarmerTables(db);
          await _createFarmActivitiesTable(db);
          await _createFarmHarvestTables(db);
          await _createFarmActivityCorrectionsTable(db);
          await _createFarmRecordCorrectionsTable(db);
          await _createTraderRecordCorrectionsTable(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) await _createPartyTables(db);
          if (oldVersion < 3) await _createSalesTable(db);
          if (oldVersion < 4) await _createPaymentsTable(db);
          if (oldVersion < 5) await _createStockMovementsTable(db);
          if (oldVersion < 6) await _createFarmerTables(db);
          if (oldVersion < 7) await _createFarmActivitiesTable(db);
          if (oldVersion < 8) await _createFarmHarvestTables(db);
          if (oldVersion < 9) await _createFarmActivityCorrectionsTable(db);
          if (oldVersion < 10) await _createFarmRecordCorrectionsTable(db);
          if (oldVersion < 11) await _createTraderRecordCorrectionsTable(db);
          if (oldVersion < 12) await _createPurchaseRecordCorrectionsTable(db);
          if (oldVersion < 13) await _createQuantityCorrectionsTable(db);
        },
      ),
    );
    return _database!;
  }

  Future<void> _createPurchaseTable(DatabaseExecutor db) async {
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
  }

  Future<void> _createPurchaseRecordCorrectionsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE purchase_record_corrections (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        purchase_id INTEGER NOT NULL,
        previous_value INTEGER NOT NULL,
        corrected_value INTEGER NOT NULL CHECK(corrected_value > 0),
        delta INTEGER NOT NULL CHECK(delta != 0),
        reason TEXT NOT NULL CHECK(length(trim(reason)) > 0),
        created_at TEXT NOT NULL,
        CHECK(corrected_value - previous_value = delta),
        FOREIGN KEY(purchase_id) REFERENCES purchases(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute(
      'CREATE INDEX purchase_record_corrections_purchase_idx '
      'ON purchase_record_corrections(purchase_id, id)',
    );
    await db.execute('''
      CREATE TRIGGER purchase_record_corrections_no_update
      BEFORE UPDATE ON purchase_record_corrections
      BEGIN
        SELECT RAISE(ABORT, 'Purchase correction history is immutable');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER purchase_record_corrections_no_delete
      BEFORE DELETE ON purchase_record_corrections
      BEGIN
        SELECT RAISE(ABORT, 'Purchase correction history is immutable');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER purchases_with_corrections_no_update
      BEFORE UPDATE ON purchases
      WHEN EXISTS (
        SELECT 1 FROM purchase_record_corrections
        WHERE purchase_id = OLD.id
      )
      BEGIN
        SELECT RAISE(ABORT, 'Purchase with correction history cannot be changed');
      END
    ''');
  }

  Future<void> _createQuantityCorrectionsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE quantity_corrections (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        record_type TEXT NOT NULL CHECK(record_type IN ('purchase', 'sale')),
        record_id INTEGER NOT NULL,
        previous_quantity_milli INTEGER NOT NULL CHECK(previous_quantity_milli > 0),
        corrected_quantity_milli INTEGER NOT NULL CHECK(corrected_quantity_milli > 0),
        delta_quantity_milli INTEGER NOT NULL CHECK(delta_quantity_milli != 0),
        reason TEXT NOT NULL CHECK(length(trim(reason)) > 0),
        created_at TEXT NOT NULL,
        CHECK(corrected_quantity_milli - previous_quantity_milli = delta_quantity_milli)
      )
    ''');
    await db.execute(
      'CREATE INDEX quantity_corrections_target_idx '
      'ON quantity_corrections(record_type, record_id, id)',
    );
    await db.execute('''
      CREATE TRIGGER quantity_corrections_target_exists
      BEFORE INSERT ON quantity_corrections
      WHEN (NEW.record_type = 'purchase' AND NOT EXISTS (
        SELECT 1 FROM purchases WHERE id = NEW.record_id
      )) OR (NEW.record_type = 'sale' AND NOT EXISTS (
        SELECT 1 FROM sales WHERE id = NEW.record_id
      ))
      BEGIN
        SELECT RAISE(ABORT, 'Quantity correction target does not exist');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER sales_with_quantity_corrections_no_update
      BEFORE UPDATE ON sales
      WHEN EXISTS (
        SELECT 1 FROM quantity_corrections
        WHERE record_type = 'sale' AND record_id = OLD.id
      )
      BEGIN
        SELECT RAISE(ABORT, 'Sale with quantity corrections cannot be changed');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER quantity_corrections_no_update
      BEFORE UPDATE ON quantity_corrections
      BEGIN
        SELECT RAISE(ABORT, 'Quantity correction history is immutable');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER quantity_corrections_no_delete
      BEFORE DELETE ON quantity_corrections
      BEGIN
        SELECT RAISE(ABORT, 'Quantity correction history is immutable');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER purchases_with_quantity_corrections_no_delete
      BEFORE DELETE ON purchases
      WHEN EXISTS (
        SELECT 1 FROM quantity_corrections
        WHERE record_type = 'purchase' AND record_id = OLD.id
      )
      BEGIN
        SELECT RAISE(ABORT, 'Purchase with quantity corrections cannot be deleted');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER purchases_with_quantity_corrections_no_update
      BEFORE UPDATE ON purchases
      WHEN EXISTS (
        SELECT 1 FROM quantity_corrections
        WHERE record_type = 'purchase' AND record_id = OLD.id
      )
      BEGIN
        SELECT RAISE(ABORT, 'Purchase with quantity corrections cannot be changed');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER sales_with_quantity_corrections_no_delete
      BEFORE DELETE ON sales
      WHEN EXISTS (
        SELECT 1 FROM quantity_corrections
        WHERE record_type = 'sale' AND record_id = OLD.id
      )
      BEGIN
        SELECT RAISE(ABORT, 'Sale with quantity corrections cannot be deleted');
      END
    ''');
  }

  Future<void> _createPartyTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE parties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL CHECK(category IN ('Supplier', 'Customer', 'Both')),
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE party_ledger_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        party_id INTEGER NOT NULL,
        description TEXT NOT NULL,
        amount_paisa INTEGER NOT NULL CHECK(amount_paisa > 0),
        balance_delta_paisa INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY(party_id) REFERENCES parties(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX party_ledger_party_created_idx ON party_ledger_entries(party_id, created_at)',
    );
  }

  Future<void> _createSalesTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        buyer TEXT NOT NULL,
        party_id INTEGER NOT NULL,
        variety TEXT NOT NULL,
        quantity TEXT NOT NULL,
        unit TEXT NOT NULL,
        rate TEXT NOT NULL,
        total_paisa INTEGER NOT NULL CHECK(total_paisa > 0),
        created_at TEXT NOT NULL,
        FOREIGN KEY(party_id) REFERENCES parties(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('CREATE INDEX sales_created_at_idx ON sales(created_at)');
    await db.execute('CREATE INDEX sales_party_id_idx ON sales(party_id)');
  }

  Future<void> _createPaymentsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        party_id INTEGER NOT NULL,
        party_name TEXT NOT NULL,
        direction TEXT NOT NULL CHECK(direction IN ('Received', 'Paid')),
        description TEXT NOT NULL,
        amount_paisa INTEGER NOT NULL CHECK(amount_paisa > 0),
        created_at TEXT NOT NULL,
        FOREIGN KEY(party_id) REFERENCES parties(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('CREATE INDEX payments_created_at_idx ON payments(created_at)');
    await db.execute('CREATE INDEX payments_party_id_idx ON payments(party_id)');
  }

  Future<void> _createStockMovementsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE stock_movements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        variety TEXT NOT NULL,
        unit TEXT NOT NULL,
        movement_type TEXT NOT NULL CHECK(movement_type IN ('Opening', 'Increase', 'Decrease')),
        quantity_milli INTEGER NOT NULL CHECK(quantity_milli > 0),
        reason TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX stock_movements_created_at_idx ON stock_movements(created_at)',
    );
    await db.execute(
      'CREATE INDEX stock_movements_variety_unit_idx ON stock_movements(variety, unit)',
    );
  }

  Future<void> _createFarmerTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE farmer_profiles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        village TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE farm_fields (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        area_milli INTEGER NOT NULL CHECK(area_milli > 0),
        area_unit TEXT NOT NULL CHECK(area_unit IN ('Acre', 'Hectare')),
        land_status TEXT NOT NULL CHECK(land_status IN ('Owned', 'Rented', 'Shared', 'Other')),
        location TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE crop_seasons (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        field_id INTEGER NOT NULL,
        crop TEXT NOT NULL,
        variety TEXT NOT NULL DEFAULT '',
        season TEXT NOT NULL,
        sowing_date TEXT NOT NULL DEFAULT '',
        expected_harvest_date TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY(field_id) REFERENCES farm_fields(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('CREATE INDEX crop_seasons_field_id_idx ON crop_seasons(field_id)');
  }


  Future<void> _createFarmActivitiesTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE farm_activities (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        season_id INTEGER NOT NULL,
        activity_type TEXT NOT NULL CHECK(activity_type IN (
          'Land preparation', 'Seed', 'Fertilizer', 'Spray',
          'Irrigation', 'Labour', 'Machinery', 'Transport', 'Other'
        )),
        description TEXT NOT NULL,
        quantity_milli INTEGER CHECK(quantity_milli IS NULL OR quantity_milli > 0),
        unit TEXT NOT NULL DEFAULT '',
        amount_paisa INTEGER NOT NULL CHECK(amount_paisa >= 0),
        occurred_on TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY(season_id) REFERENCES crop_seasons(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_activities_season_date_idx ON farm_activities(season_id, occurred_on)',
    );
  }

  Future<void> _createFarmHarvestTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE farm_harvests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        season_id INTEGER NOT NULL,
        quantity_milli INTEGER NOT NULL CHECK(quantity_milli > 0),
        unit TEXT NOT NULL CHECK(unit IN ('Maund', 'Kg', 'Bora')),
        quality TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        harvested_on TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY(season_id) REFERENCES crop_seasons(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_harvests_season_date_idx ON farm_harvests(season_id, harvested_on)',
    );
    await db.execute('''
      CREATE TABLE farm_income (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        season_id INTEGER NOT NULL,
        harvest_id INTEGER,
        buyer TEXT NOT NULL DEFAULT '',
        description TEXT NOT NULL,
        amount_paisa INTEGER NOT NULL CHECK(amount_paisa > 0),
        quantity_milli INTEGER CHECK(quantity_milli IS NULL OR quantity_milli > 0),
        unit TEXT NOT NULL DEFAULT '',
        sale_on TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY(season_id) REFERENCES crop_seasons(id) ON DELETE RESTRICT,
        FOREIGN KEY(harvest_id) REFERENCES farm_harvests(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_income_season_date_idx ON farm_income(season_id, sale_on)',
    );
    await db.execute(
      'CREATE INDEX farm_income_harvest_id_idx ON farm_income(harvest_id)',
    );
  }

  Future<void> _createFarmActivityCorrectionsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE farm_activity_corrections (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        activity_id INTEGER NOT NULL,
        previous_amount_paisa INTEGER NOT NULL CHECK(previous_amount_paisa >= 0),
        corrected_amount_paisa INTEGER NOT NULL CHECK(corrected_amount_paisa >= 0),
        delta_paisa INTEGER NOT NULL CHECK(delta_paisa != 0),
        reason TEXT NOT NULL CHECK(length(trim(reason)) > 0),
        created_at TEXT NOT NULL,
        FOREIGN KEY(activity_id) REFERENCES farm_activities(id) ON DELETE RESTRICT,
        CHECK(corrected_amount_paisa - previous_amount_paisa = delta_paisa)
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_activity_corrections_activity_idx '
      'ON farm_activity_corrections(activity_id, id)',
    );
    await db.execute('''
      CREATE TRIGGER farm_activity_corrections_no_update
      BEFORE UPDATE ON farm_activity_corrections
      BEGIN
        SELECT RAISE(ABORT, 'Expense correction history is immutable');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER farm_activity_corrections_no_delete
      BEFORE DELETE ON farm_activity_corrections
      BEGIN
        SELECT RAISE(ABORT, 'Expense correction history is immutable');
      END
    ''');
  }

  Future<void> _createFarmRecordCorrectionsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE farm_record_corrections (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        record_type TEXT NOT NULL CHECK(record_type IN ('harvest', 'income')),
        record_id INTEGER NOT NULL,
        previous_value INTEGER NOT NULL CHECK(previous_value >= 0),
        corrected_value INTEGER NOT NULL CHECK(corrected_value >= 0),
        delta INTEGER NOT NULL CHECK(delta != 0),
        reason TEXT NOT NULL CHECK(length(trim(reason)) > 0),
        created_at TEXT NOT NULL,
        CHECK(corrected_value - previous_value = delta)
      )
    ''');
    await db.execute(
      'CREATE INDEX farm_record_corrections_record_idx '
      'ON farm_record_corrections(record_type, record_id, id)',
    );
    await db.execute('''
      CREATE TRIGGER farm_record_corrections_target_exists
      BEFORE INSERT ON farm_record_corrections
      WHEN (NEW.record_type = 'harvest' AND NOT EXISTS (
        SELECT 1 FROM farm_harvests WHERE id = NEW.record_id
      )) OR (NEW.record_type = 'income' AND NOT EXISTS (
        SELECT 1 FROM farm_income WHERE id = NEW.record_id
      ))
      BEGIN
        SELECT RAISE(ABORT, 'Farm correction target does not exist');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER farm_harvests_with_corrections_no_delete
      BEFORE DELETE ON farm_harvests
      WHEN EXISTS (
        SELECT 1 FROM farm_record_corrections
        WHERE record_type = 'harvest' AND record_id = OLD.id
      )
      BEGIN
        SELECT RAISE(ABORT, 'Harvest with correction history cannot be deleted');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER farm_income_with_corrections_no_delete
      BEFORE DELETE ON farm_income
      WHEN EXISTS (
        SELECT 1 FROM farm_record_corrections
        WHERE record_type = 'income' AND record_id = OLD.id
      )
      BEGIN
        SELECT RAISE(ABORT, 'Income with correction history cannot be deleted');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER farm_record_corrections_no_update
      BEFORE UPDATE ON farm_record_corrections
      BEGIN
        SELECT RAISE(ABORT, 'Farm record correction history is immutable');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER farm_record_corrections_no_delete
      BEFORE DELETE ON farm_record_corrections
      BEGIN
        SELECT RAISE(ABORT, 'Farm record correction history is immutable');
      END
    ''');
  }

  Future<void> _createTraderRecordCorrectionsTable(DatabaseExecutor db) async {
    await db.execute(
      "ALTER TABLE party_ledger_entries ADD COLUMN source_type TEXT NOT NULL DEFAULT 'legacy' CHECK(source_type IN ('legacy', 'manual', 'sale', 'payment', 'correction'))",
    );
    await db.execute(
      'ALTER TABLE party_ledger_entries ADD COLUMN source_id INTEGER',
    );
    await db.execute('''
      CREATE TABLE trader_record_corrections (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        record_type TEXT NOT NULL CHECK(record_type IN ('sale', 'payment', 'ledger')),
        record_id INTEGER NOT NULL,
        previous_value INTEGER NOT NULL,
        corrected_value INTEGER NOT NULL,
        delta INTEGER NOT NULL CHECK(delta != 0),
        reason TEXT NOT NULL CHECK(length(trim(reason)) > 0),
        created_at TEXT NOT NULL,
        CHECK(corrected_value - previous_value = delta)
      )
    ''');
    await db.execute(
      'CREATE INDEX trader_record_corrections_record_idx '
      'ON trader_record_corrections(record_type, record_id, id)',
    );
    await db.execute('''
      CREATE TRIGGER trader_record_corrections_target_exists
      BEFORE INSERT ON trader_record_corrections
      WHEN (NEW.record_type = 'sale' AND NOT EXISTS (
        SELECT 1 FROM sales WHERE id = NEW.record_id
      )) OR (NEW.record_type = 'payment' AND NOT EXISTS (
        SELECT 1 FROM payments WHERE id = NEW.record_id
      )) OR (NEW.record_type = 'ledger' AND NOT EXISTS (
        SELECT 1 FROM party_ledger_entries WHERE id = NEW.record_id
      ))
      BEGIN
        SELECT RAISE(ABORT, 'Trader correction target does not exist');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER trader_record_corrections_no_update
      BEFORE UPDATE ON trader_record_corrections
      BEGIN
        SELECT RAISE(ABORT, 'Trader correction history is immutable');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER trader_record_corrections_no_delete
      BEFORE DELETE ON trader_record_corrections
      BEGIN
        SELECT RAISE(ABORT, 'Trader correction history is immutable');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER sales_with_corrections_no_delete
      BEFORE DELETE ON sales
      WHEN EXISTS (
        SELECT 1 FROM trader_record_corrections
        WHERE record_type = 'sale' AND record_id = OLD.id
      )
      BEGIN
        SELECT RAISE(ABORT, 'Sale with correction history cannot be deleted');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER payments_with_corrections_no_delete
      BEFORE DELETE ON payments
      WHEN EXISTS (
        SELECT 1 FROM trader_record_corrections
        WHERE record_type = 'payment' AND record_id = OLD.id
      )
      BEGIN
        SELECT RAISE(ABORT, 'Payment with correction history cannot be deleted');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER ledger_with_corrections_no_delete
      BEFORE DELETE ON party_ledger_entries
      WHEN EXISTS (
        SELECT 1 FROM trader_record_corrections
        WHERE record_type = 'ledger' AND record_id = OLD.id
      )
      BEGIN
        SELECT RAISE(ABORT, 'Ledger entry with correction history cannot be deleted');
      END
    ''');
  }

  Future<int> insertStockMovement(StockMovementRecord movement) async {
    final db = await database;
    final values = movement.toMap()..remove('id');
    return db.insert(
      'stock_movements',
      values,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<List<StockMovementRecord>> getStockMovements() async {
    final db = await database;
    final rows = await db.query('stock_movements', orderBy: 'id DESC');
    return rows.map(StockMovementRecord.fromMap).toList(growable: false);
  }

  Future<List<PaymentRecord>> getPayments() async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT p.*, p.amount_paisa + COALESCE(('
      "SELECT SUM(c.delta) FROM trader_record_corrections c "
      "WHERE c.record_type = 'payment' AND c.record_id = p.id), 0) "
      'AS effective_amount_paisa, (SELECT COUNT(*) FROM trader_record_corrections c '
      "WHERE c.record_type = 'payment' AND c.record_id = p.id) AS correction_count "
      'FROM payments p ORDER BY p.id DESC',
    );
    return rows.map(PaymentRecord.fromMap).toList(growable: false);
  }

  Future<int> insertPaymentWithLedgerEntry(PaymentRecord payment) async {
    final db = await database;
    return db.transaction((txn) async {
      final parties = await txn.query(
        'parties',
        columns: ['category'],
        where: 'id = ?',
        whereArgs: [payment.partyId],
        limit: 1,
      );
      if (parties.isEmpty) throw ArgumentError('Party does not exist.');
      final category = parties.first['category'] as String;
      final directionAllowed = payment.direction == 'Received'
          ? category == 'Customer' || category == 'Both'
          : category == 'Supplier' || category == 'Both';
      if (!directionAllowed) {
        throw ArgumentError('Payment direction does not match party category.');
      }
      final values = payment.toMap()..remove('id');
      final paymentId = await txn.insert(
        'payments',
        values,
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      // Positive balance means the party owes the business.
      // Money received reduces receivable; money paid reduces payable.
      final delta = payment.direction == 'Received'
          ? -payment.amountPaisa
          : payment.amountPaisa;
      await txn.insert(
        'party_ledger_entries',
        {
          'party_id': payment.partyId,
          'description': payment.description,
          'amount_paisa': payment.amountPaisa,
          'balance_delta_paisa': delta,
          'source_type': 'payment',
          'source_id': paymentId,
          'created_at': payment.createdAt,
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      return paymentId;
    });
  }

  Future<int> insertPurchase(PurchaseRecord record) async {
    final db = await database;
    final values = record.toMap()..remove('id');
    return db.insert('purchases', values,
        conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<List<PurchaseRecord>> getPurchases() async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT p.*, p.total_paisa + COALESCE(('
      'SELECT SUM(c.delta) FROM purchase_record_corrections c '
      'WHERE c.purchase_id = p.id), 0) AS effective_total_paisa, '
      '(SELECT COUNT(*) FROM purchase_record_corrections c '
      'WHERE c.purchase_id = p.id) AS correction_count, '
      'COALESCE((SELECT SUM(q.delta_quantity_milli) FROM quantity_corrections q '
      "WHERE q.record_type = 'purchase' AND q.record_id = p.id), 0) "
      'AS quantity_delta_milli, '
      '(SELECT COUNT(*) FROM quantity_corrections q '
      "WHERE q.record_type = 'purchase' AND q.record_id = p.id) "
      'AS quantity_correction_count '
      'FROM purchases p ORDER BY p.id DESC',
    ).then((rows) => rows.map((row) {
      final quantity = parseScaledNumber(row['quantity'] as String, scale: 3) ?? 0;
      return <String, Object?>{
        ...row,
        'effective_quantity_milli':
            quantity + ((row['quantity_delta_milli'] as int?) ?? 0),
      };
    }).toList(growable: false));
    return rows.map(PurchaseRecord.fromMap).toList(growable: false);
  }

  Future<int> correctPurchaseTotal({
    required int purchaseId,
    required int correctedValue,
    required String reason,
  }) async {
    if (correctedValue <= 0 || reason.trim().isEmpty) {
      throw ArgumentError('A positive total and correction reason are required.');
    }
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'purchases',
        columns: ['total_paisa'],
        where: 'id = ?',
        whereArgs: [purchaseId],
        limit: 1,
      );
      if (rows.isEmpty) throw ArgumentError('Purchase record not found.');
      final original = rows.first['total_paisa'] as int;
      final prior = await txn.rawQuery(
        'SELECT COALESCE(SUM(delta), 0) AS total '
        'FROM purchase_record_corrections WHERE purchase_id = ?',
        [purchaseId],
      );
      final previous = original + ((prior.first['total'] as int?) ?? 0);
      if (previous == correctedValue) {
        throw ArgumentError('Corrected purchase total is unchanged.');
      }
      final delta = correctedValue - previous;
      return txn.insert('purchase_record_corrections', {
        'purchase_id': purchaseId,
        'previous_value': previous,
        'corrected_value': correctedValue,
        'delta': delta,
        'reason': reason.trim(),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    });
  }

  Future<List<Map<String, Object?>>> listPurchaseCorrections(
    int purchaseId,
  ) async {
    final db = await database;
    return db.query(
      'purchase_record_corrections',
      where: 'purchase_id = ?',
      whereArgs: [purchaseId],
      orderBy: 'id DESC',
    );
  }

  Future<int> correctRecordQuantity({
    required String recordType,
    required int recordId,
    required int correctedQuantityMilli,
    required String reason,
  }) async {
    if (!{'purchase', 'sale'}.contains(recordType)) {
      throw ArgumentError('Unsupported quantity correction type.');
    }
    if (correctedQuantityMilli <= 0 || reason.trim().isEmpty) {
      throw ArgumentError('Positive quantity and correction reason are required.');
    }
    final db = await database;
    return db.transaction((txn) async {
      final table = recordType == 'purchase' ? 'purchases' : 'sales';
      final rows = await txn.query(
        table,
        where: 'id = ?',
        whereArgs: [recordId],
        limit: 1,
      );
      if (rows.isEmpty) throw ArgumentError('Record not found.');
      final row = rows.single;
      final originalQuantity =
          parseScaledNumber(row['quantity'] as String, scale: 3);
      if (originalQuantity == null || originalQuantity <= 0) {
        throw StateError('Stored quantity is invalid.');
      }
      final priorQuantityRows = await txn.rawQuery(
        'SELECT COALESCE(SUM(delta_quantity_milli), 0) AS total '
        'FROM quantity_corrections WHERE record_type = ? AND record_id = ?',
        [recordType, recordId],
      );
      final previousQuantity =
          originalQuantity + ((priorQuantityRows.first['total'] as int?) ?? 0);
      if (previousQuantity == correctedQuantityMilli) {
        throw ArgumentError('Corrected quantity is unchanged.');
      }
      final ratePaisa = parseScaledNumber(row['rate'] as String, scale: 2);
      if (ratePaisa == null || ratePaisa <= 0) {
        throw StateError('Stored rate is invalid.');
      }
      final correctedTotal = (correctedQuantityMilli * ratePaisa + 500) ~/ 1000;
      final now = DateTime.now().toUtc().toIso8601String();
      final quantityCorrectionId = await txn.insert('quantity_corrections', {
        'record_type': recordType,
        'record_id': recordId,
        'previous_quantity_milli': previousQuantity,
        'corrected_quantity_milli': correctedQuantityMilli,
        'delta_quantity_milli': correctedQuantityMilli - previousQuantity,
        'reason': reason.trim(),
        'created_at': now,
      });
      if (recordType == 'purchase') {
        final priorAmountRows = await txn.rawQuery(
          'SELECT COALESCE(SUM(delta), 0) AS total '
          'FROM purchase_record_corrections WHERE purchase_id = ?',
          [recordId],
        );
        final previousTotal = (row['total_paisa'] as int) +
            ((priorAmountRows.first['total'] as int?) ?? 0);
        if (previousTotal != correctedTotal) {
          await txn.insert('purchase_record_corrections', {
            'purchase_id': recordId,
            'previous_value': previousTotal,
            'corrected_value': correctedTotal,
            'delta': correctedTotal - previousTotal,
            'reason': 'Quantity correction #$quantityCorrectionId: ${reason.trim()}',
            'created_at': now,
          });
        }
      } else {
        final priorAmountRows = await txn.rawQuery(
          'SELECT COALESCE(SUM(delta), 0) AS total '
          'FROM trader_record_corrections WHERE record_type = ? AND record_id = ?',
          ['sale', recordId],
        );
        final previousTotal = (row['total_paisa'] as int) +
            ((priorAmountRows.first['total'] as int?) ?? 0);
        if (previousTotal != correctedTotal) {
          final delta = correctedTotal - previousTotal;
          final partyId = row['party_id'] as int;
          final correctionId = await txn.insert('trader_record_corrections', {
            'record_type': 'sale',
            'record_id': recordId,
            'previous_value': previousTotal,
            'corrected_value': correctedTotal,
            'delta': delta,
            'reason': 'Quantity correction #$quantityCorrectionId: ${reason.trim()}',
            'created_at': now,
          });
          await txn.insert('party_ledger_entries', {
            'party_id': partyId,
            'description': 'Sale quantity correction #$correctionId',
            'amount_paisa': delta.abs(),
            'balance_delta_paisa': delta,
            'source_type': 'correction',
            'source_id': correctionId,
            'created_at': now,
          });
        }
      }
      return quantityCorrectionId;
    });
  }

  Future<List<Map<String, Object?>>> listQuantityCorrections({
    required String recordType,
    required int recordId,
  }) async {
    if (!{'purchase', 'sale'}.contains(recordType)) {
      throw ArgumentError('Unsupported quantity correction type.');
    }
    final db = await database;
    return db.query(
      'quantity_corrections',
      where: 'record_type = ? AND record_id = ?',
      whereArgs: [recordType, recordId],
      orderBy: 'id DESC',
    );
  }

  Future<int> insertParty(PartyRecord party) async {
    final db = await database;
    final values = party.toMap()..remove('id');
    return db.insert('parties', values,
        conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<List<PartyRecord>> getParties() async {
    final db = await database;
    final rows = await db.query('parties', orderBy: 'name COLLATE NOCASE ASC');
    return rows.map(PartyRecord.fromMap).toList(growable: false);
  }

  Future<int> insertPartyLedgerEntry(PartyLedgerEntry entry) async {
    final db = await database;
    final values = entry.toMap()..remove('id');
    values['source_type'] = 'manual';
    return db.insert('party_ledger_entries', values,
        conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<List<PartyLedgerEntry>> getPartyLedgerEntries(int partyId) async {
    final db = await database;
    final rows = await db.query(
      'party_ledger_entries',
      where: 'party_id = ?',
      whereArgs: [partyId],
      orderBy: 'id DESC',
    );
    return rows.map(PartyLedgerEntry.fromMap).toList(growable: false);
  }

  Future<int> getPartyBalancePaisa(int partyId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COALESCE(SUM(balance_delta_paisa), 0) AS balance '
      'FROM party_ledger_entries WHERE party_id = ?',
      [partyId],
    );
    return (result.first['balance'] as int?) ?? 0;
  }

  Future<List<SaleRecord>> getSales() async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT s.*, s.total_paisa + COALESCE(('
      "SELECT SUM(c.delta) FROM trader_record_corrections c "
      "WHERE c.record_type = 'sale' AND c.record_id = s.id), 0) "
      'AS effective_total_paisa, (SELECT COUNT(*) FROM trader_record_corrections c '
      "WHERE c.record_type = 'sale' AND c.record_id = s.id) AS correction_count, "
      "COALESCE((SELECT SUM(q.delta_quantity_milli) FROM quantity_corrections q "
      "WHERE q.record_type = 'sale' AND q.record_id = s.id), 0) "
      'AS quantity_delta_milli, (SELECT COUNT(*) FROM quantity_corrections q '
      "WHERE q.record_type = 'sale' AND q.record_id = s.id) AS quantity_correction_count "
      'FROM sales s ORDER BY s.id DESC',
    ).then((rows) => rows.map((row) {
      final quantity = parseScaledNumber(row['quantity'] as String, scale: 3) ?? 0;
      return <String, Object?>{
        ...row,
        'effective_quantity_milli':
            quantity + ((row['quantity_delta_milli'] as int?) ?? 0),
      };
    }).toList(growable: false));
    return rows.map(SaleRecord.fromMap).toList(growable: false);
  }

  Future<int> insertSaleWithReceivable(SaleRecord sale) async {
    final db = await database;
    return db.transaction((txn) async {
      final parties = await txn.query(
        'parties',
        columns: ['category'],
        where: 'id = ?',
        whereArgs: [sale.partyId],
        limit: 1,
      );
      if (parties.isEmpty ||
          !['Customer', 'Both'].contains(parties.first['category'])) {
        throw ArgumentError('Sale buyer must be a customer or Both party.');
      }
      final saleValues = sale.toMap()..remove('id');
      final saleId = await txn.insert(
        'sales',
        saleValues,
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      await txn.insert(
        'party_ledger_entries',
        {
          'party_id': sale.partyId,
          'description': 'Sale #$saleId — ${sale.variety}',
          'amount_paisa': sale.totalPaisa,
          'balance_delta_paisa': sale.totalPaisa,
          'source_type': 'sale',
          'source_id': saleId,
          'created_at': sale.createdAt,
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      return saleId;
    });
  }

  Future<int> correctTraderRecord({
    required String recordType,
    required int recordId,
    required int correctedValue,
    required String reason,
  }) async {
    if (!{'sale', 'payment', 'ledger'}.contains(recordType)) {
      throw ArgumentError('Unsupported trader record type.');
    }
    if (reason.trim().isEmpty) {
      throw ArgumentError('Correction reason is required.');
    }
    if (recordType != 'ledger' && correctedValue <= 0) {
      throw ArgumentError('Corrected sale/payment amount must be positive.');
    }
    final db = await database;
    return db.transaction((txn) async {
      final table = recordType == 'sale'
          ? 'sales'
          : recordType == 'payment'
              ? 'payments'
              : 'party_ledger_entries';
      final column = recordType == 'sale'
          ? 'total_paisa'
          : recordType == 'payment'
              ? 'amount_paisa'
              : 'balance_delta_paisa';
      final rows = await txn.query(
        table,
        columns: recordType == 'payment'
            ? [column, 'party_id', 'direction']
            : recordType == 'ledger'
                ? [column, 'party_id', 'source_type']
                : [column, 'party_id'],
        where: 'id = ?',
        whereArgs: [recordId],
        limit: 1,
      );
      if (rows.isEmpty) throw ArgumentError('Trader record not found.');
      if (recordType == 'ledger' && rows.first['source_type'] != 'manual') {
        throw ArgumentError('Only manual Khata entries can be corrected here.');
      }
      final original = rows.first[column] as int;
      final correctionRows = await txn.rawQuery(
        'SELECT COALESCE(SUM(delta), 0) AS total '
        'FROM trader_record_corrections WHERE record_type = ? AND record_id = ?',
        [recordType, recordId],
      );
      final previous = original + ((correctionRows.first['total'] as int?) ?? 0);
      if (previous == correctedValue) {
        throw ArgumentError('Corrected value is unchanged.');
      }
      final delta = correctedValue - previous;
      final partyId = rows.first['party_id'] as int;
      final ledgerDelta = recordType == 'payment'
          ? (rows.first['direction'] == 'Received' ? -delta : delta)
          : delta;
      final correctionId = await txn.insert('trader_record_corrections', {
        'record_type': recordType,
        'record_id': recordId,
        'previous_value': previous,
        'corrected_value': correctedValue,
        'delta': delta,
        'reason': reason.trim(),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      await txn.insert('party_ledger_entries', {
        'party_id': partyId,
        'description': 'Correction #$correctionId • $recordType #$recordId: ${reason.trim()}',
        'amount_paisa': ledgerDelta.abs(),
        'balance_delta_paisa': ledgerDelta,
        'source_type': 'correction',
        'source_id': correctionId,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      return correctionId;
    });
  }

  Future<List<Map<String, Object?>>> listTraderRecordCorrections({
    required String recordType,
    required int recordId,
  }) async {
    if (!{'sale', 'payment', 'ledger'}.contains(recordType)) {
      throw ArgumentError('Unsupported trader record type.');
    }
    final db = await database;
    return db.query(
      'trader_record_corrections',
      where: 'record_type = ? AND record_id = ?',
      whereArgs: [recordType, recordId],
      orderBy: 'id DESC',
    );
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
