import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:paddy_app/data/local_database.dart';
import 'package:paddy_app/data/purchase_repository.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('purchase total corrections append history and preserve original amount', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_purchase_correction_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final purchases = PurchaseRepository(database);
    final purchaseId = await purchases.savePurchase(
      supplier: 'Ali Supplier',
      variety: 'IRRI-6',
      quantity: '10',
      unit: 'Maund',
      rate: '2500',
    );

    await purchases.correctTotal(
      purchaseId: purchaseId,
      correctedAmount: '24000',
      reason: 'Rate slip correction',
    );
    await purchases.correctTotal(
      purchaseId: purchaseId,
      correctedAmount: '24500.75',
      reason: 'Supplier invoice verified',
    );

    final record = (await purchases.listPurchases()).single;
    expect(record.totalPaisa, 2500000);
    expect(record.currentTotalPaisa, 2450075);
    expect(record.correctionCount, 2);
    final history = await purchases.correctionHistory(purchaseId);
    expect(history, hasLength(2));
    expect(history.first['previous_value'], 2400000);
    expect(history.first['corrected_value'], 2450075);
    expect(history.first['reason'], 'Supplier invoice verified');

    final db = await database.database;
    final original = await db.query(
      'purchases',
      columns: ['total_paisa'],
      where: 'id = ?',
      whereArgs: [purchaseId],
    );
    expect(original.single['total_paisa'], 2500000);
    await expectLater(
      db.update(
        'purchases',
        {'total_paisa': 1},
        where: 'id = ?',
        whereArgs: [purchaseId],
      ),
      throwsA(anything),
    );
    await expectLater(
      db.update(
        'purchase_record_corrections',
        {'reason': 'tampered'},
        where: 'purchase_id = ?',
        whereArgs: [purchaseId],
      ),
      throwsA(anything),
    );
    await expectLater(
      db.delete(
        'purchase_record_corrections',
        where: 'purchase_id = ?',
        whereArgs: [purchaseId],
      ),
      throwsA(anything),
    );
    await expectLater(
      purchases.correctTotal(
        purchaseId: purchaseId,
        correctedAmount: '24500.75',
        reason: 'Unchanged',
      ),
      throwsArgumentError,
    );
    await expectLater(
      purchases.correctTotal(
        purchaseId: purchaseId,
        correctedAmount: '0',
        reason: 'Invalid zero',
      ),
      throwsArgumentError,
    );
    await expectLater(
      purchases.correctTotal(
        purchaseId: purchaseId,
        correctedAmount: '25000',
        reason: ' ',
      ),
      throwsArgumentError,
    );

    await database.close();
    await directory.delete(recursive: true);
  });

  test('purchase correction rejects missing purchase record', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_missing_purchase_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final purchases = PurchaseRepository(database);
    await expectLater(
      purchases.correctTotal(
        purchaseId: 999999,
        correctedAmount: '100',
        reason: 'Missing purchase',
      ),
      throwsArgumentError,
    );
    await database.close();
    await directory.delete(recursive: true);
  });
}
