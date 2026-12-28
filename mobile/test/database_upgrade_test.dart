import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:paddy_app/data/local_database.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('upgrades an existing version 7 database to quantity correction schema version 13', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_migration_');
    final path = '${directory.path}/legacy_v7.db';

    final legacy = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 7,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE purchases (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              supplier TEXT NOT NULL,
              variety TEXT NOT NULL,
              quantity TEXT NOT NULL,
              unit TEXT NOT NULL,
              rate TEXT NOT NULL,
              total_paisa INTEGER NOT NULL,
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE parties (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              phone TEXT NOT NULL DEFAULT '',
              category TEXT NOT NULL,
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE party_ledger_entries (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              party_id INTEGER NOT NULL,
              description TEXT NOT NULL,
              amount_paisa INTEGER NOT NULL,
              balance_delta_paisa INTEGER NOT NULL,
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE sales (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              party_id INTEGER NOT NULL,
              total_paisa INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE payments (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              party_id INTEGER NOT NULL,
              direction TEXT NOT NULL,
              amount_paisa INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE farm_fields (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              area_milli INTEGER NOT NULL,
              area_unit TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE crop_seasons (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              field_id INTEGER NOT NULL,
              FOREIGN KEY(field_id) REFERENCES farm_fields(id)
            )
          ''');
          await db.execute('''
            CREATE TABLE farm_activities (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              season_id INTEGER NOT NULL,
              amount_paisa INTEGER NOT NULL
            )
          ''');
        },
      ),
    );
    final legacyPurchaseId = await legacy.insert('purchases', {
      'supplier': 'Old Supplier',
      'variety': 'IRRI-6',
      'quantity': '2',
      'unit': 'Maund',
      'rate': '2500',
      'total_paisa': 500000,
      'created_at': '2026-01-01T00:00:00Z',
    });
    final legacyPartyId = await legacy.insert('parties', {
      'name': 'Legacy party',
      'phone': '',
      'category': 'Customer',
      'created_at': '2026-01-01T00:00:00Z',
    });
    final legacyLedgerId = await legacy.insert('party_ledger_entries', {
      'party_id': legacyPartyId,
      'description': 'Legacy khata entry',
      'amount_paisa': 10000,
      'balance_delta_paisa': 10000,
      'created_at': '2026-01-01T00:00:00Z',
    });
    await legacy.close();

    final upgraded = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: path,
    );
    final db = await upgraded.database;
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final names = tables.map((row) => row['name'] as String).toSet();
    final version = await db.rawQuery('PRAGMA user_version');
    final ledgerColumns = await db.rawQuery('PRAGMA table_info(party_ledger_entries)');
    final ledgerColumnNames =
        ledgerColumns.map((row) => row['name'] as String).toSet();

    expect(names, contains('farm_harvests'));
    expect(names, contains('farm_income'));
    expect(names, contains('farm_activity_corrections'));
    expect(names, contains('farm_record_corrections'));
    expect(names, contains('trader_record_corrections'));
    expect(names, contains('purchase_record_corrections'));
    expect(names, contains('quantity_corrections'));
    expect(ledgerColumnNames, contains('source_type'));
    expect(ledgerColumnNames, contains('source_id'));
    final legacyLedger = await db.query(
      'party_ledger_entries',
      columns: ['source_type'],
      where: 'id = ?',
      whereArgs: [legacyLedgerId],
    );
    expect(legacyLedger.single['source_type'], 'legacy');
    final legacyPurchaseCorrections = await db.query(
      'purchase_record_corrections',
      where: 'purchase_id = ?',
      whereArgs: [legacyPurchaseId],
    );
    expect(legacyPurchaseCorrections, isEmpty);
    final legacyPurchaseRows = await db.rawQuery(
      'SELECT total_paisa + COALESCE((SELECT SUM(delta) '
      'FROM purchase_record_corrections WHERE purchase_id = purchases.id), 0) '
      'AS effective_total_paisa FROM purchases WHERE id = ?',
      [legacyPurchaseId],
    );
    expect(legacyPurchaseRows.single['effective_total_paisa'], 500000);
    expect(version.single['user_version'], 13);

    await db.close();
    await directory.delete(recursive: true);
  });
}
