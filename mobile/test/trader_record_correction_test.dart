import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:paddy_app/data/local_database.dart';
import 'package:paddy_app/data/party_repository.dart';
import 'package:paddy_app/data/payment_repository.dart';
import 'package:paddy_app/data/sale_repository.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('sale corrections append history and reverse receivable atomically', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_sale_correction_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final parties = PartyRepository(database);
    final sales = SaleRepository(database);
    final customerId = await parties.addParty(
      name: 'Sale correction customer',
      category: 'Customer',
    );
    final saleId = await sales.saveSale(
      partyId: customerId,
      buyer: 'Sale correction customer',
      variety: 'IRRI-6',
      quantity: '4',
      unit: 'Maund',
      rate: '2500',
    );

    expect(await parties.getBalancePaisa(customerId), 1000000);
    final saleLedgerEntry = (await parties.listEntries(customerId)).single;
    expect(saleLedgerEntry.sourceType, 'sale');
    await expectLater(
      parties.correctLedgerEntry(
        entryId: saleLedgerEntry.id!,
        correctedAmount: '9000',
        partyOwesUs: true,
        reason: 'Must use sale correction',
      ),
      throwsArgumentError,
    );
    await sales.correctTotal(
      saleId: saleId,
      correctedAmount: '9000',
      reason: 'Rate entered incorrectly',
    );
    await sales.correctTotal(
      saleId: saleId,
      correctedAmount: '9500',
      reason: 'Verified invoice',
    );

    final sale = (await sales.listSales()).single;
    expect(sale.totalPaisa, 1000000);
    expect(sale.currentTotalPaisa, 950000);
    expect(sale.correctionCount, 2);
    expect(await parties.getBalancePaisa(customerId), 950000);
    final history = await sales.correctionHistory(saleId);
    expect(history, hasLength(2));
    expect(history.first['previous_value'], 900000);
    expect(history.first['corrected_value'], 950000);
    expect(history.first['reason'], 'Verified invoice');

    final db = await database.database;
    final original = await db.query(
      'sales',
      columns: ['total_paisa'],
      where: 'id = ?',
      whereArgs: [saleId],
    );
    expect(original.single['total_paisa'], 1000000);
    await expectLater(
      db.delete('sales', where: 'id = ?', whereArgs: [saleId]),
      throwsA(anything),
    );
    await expectLater(
      db.update(
        'trader_record_corrections',
        {'reason': 'tampered'},
        where: 'record_type = ? AND record_id = ?',
        whereArgs: ['sale', saleId],
      ),
      throwsA(anything),
    );

    await database.close();
    await directory.delete(recursive: true);
  });

  test('sale quantity correction updates stock, sale total and customer balance atomically', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_sale_quantity_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final parties = PartyRepository(database);
    final sales = SaleRepository(database);
    final customerId = await parties.addParty(
      name: 'Quantity correction customer',
      category: 'Customer',
    );
    final saleId = await sales.saveSale(
      partyId: customerId,
      buyer: 'Quantity correction customer',
      variety: 'IRRI-6',
      quantity: '4',
      unit: 'Maund',
      rate: '2500',
    );
    expect(await parties.getBalancePaisa(customerId), 1000000);

    await sales.correctQuantity(
      saleId: saleId,
      correctedQuantity: '3.5',
      reason: 'Reweighing verified',
    );

    final sale = (await sales.listSales()).single;
    expect(sale.currentQuantityMilli, 3500);
    expect(sale.currentTotalPaisa, 875000);
    expect(sale.quantityCorrectionCount, 1);
    expect(await parties.getBalancePaisa(customerId), 875000);
    final history = await sales.quantityCorrectionHistory(saleId);
    expect(history, hasLength(1));
    expect(history.single['previous_quantity_milli'], 4000);
    expect(history.single['corrected_quantity_milli'], 3500);
    expect(history.single['reason'], 'Reweighing verified');
    final db = await database.database;
    await expectLater(
      db.update(
        'sales',
        {'quantity': '3.75'},
        where: 'id = ?',
        whereArgs: [saleId],
      ),
      throwsA(anything),
    );
    final ledger = await parties.listEntries(customerId);
    expect(ledger.fold<int>(0, (sum, entry) => sum + entry.balanceDeltaPaisa), 875000);

    await database.close();
    await directory.delete(recursive: true);
  });

  test('receipt correction adjusts customer balance in the opposite direction', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_payment_correction_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final parties = PartyRepository(database);
    final payments = PaymentRepository(database);
    final customerId = await parties.addParty(
      name: 'Payment correction customer',
      category: 'Customer',
    );
    final paymentId = await payments.savePayment(
      partyId: customerId,
      partyName: 'Payment correction customer',
      direction: 'Received',
      amount: '2500.75',
      description: 'Cash receipt',
    );
    expect(await parties.getBalancePaisa(customerId), -250075);
    final paymentLedgerEntry = (await parties.listEntries(customerId)).single;
    expect(paymentLedgerEntry.sourceType, 'payment');

    await payments.correctAmount(
      paymentId: paymentId,
      correctedAmount: '2000.25',
      reason: 'Cash count verified',
    );
    final payment = (await payments.listPayments()).single;
    expect(payment.amountPaisa, 250075);
    expect(payment.currentAmountPaisa, 200025);
    expect(payment.correctionCount, 1);
    expect(await parties.getBalancePaisa(customerId), -200025);

    await database.close();
    await directory.delete(recursive: true);
  });

  test('supplier payment correction reverses payable reduction correctly', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_supplier_payment_correction_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final parties = PartyRepository(database);
    final payments = PaymentRepository(database);
    final supplierId = await parties.addParty(
      name: 'Payment correction supplier',
      category: 'Supplier',
    );
    await parties.addLedgerEntry(
      partyId: supplierId,
      description: 'Purchase payable',
      amount: '5000',
      partyOwesUs: false,
    );
    final paymentId = await payments.savePayment(
      partyId: supplierId,
      partyName: 'Payment correction supplier',
      direction: 'Paid',
      amount: '1500',
      description: 'Bank payment',
    );
    expect(await parties.getBalancePaisa(supplierId), -350000);

    await payments.correctAmount(
      paymentId: paymentId,
      correctedAmount: '1000',
      reason: 'Bank statement verified',
    );
    expect((await payments.listPayments()).single.currentAmountPaisa, 100000);
    expect(await parties.getBalancePaisa(supplierId), -400000);

    await database.close();
    await directory.delete(recursive: true);
  });

  test('manual khata correction posts a compensating entry and preserves original', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_ledger_correction_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final parties = PartyRepository(database);
    final customerId = await parties.addParty(
      name: 'Ledger correction customer',
      category: 'Customer',
    );
    final entryId = await parties.addLedgerEntry(
      partyId: customerId,
      description: 'Opening receivable',
      amount: '500',
      partyOwesUs: true,
    );
    expect(await parties.getBalancePaisa(customerId), 50000);

    await parties.correctLedgerEntry(
      entryId: entryId,
      correctedAmount: '450',
      partyOwesUs: true,
      reason: 'Opening balance verified',
    );
    expect(await parties.getBalancePaisa(customerId), 45000);
    final entries = await parties.listEntries(customerId);
    expect(entries, hasLength(2));
    expect(entries.first.balanceDeltaPaisa, -5000);
    expect(entries.first.description, contains('Correction'));
    expect(entries.first.sourceType, 'correction');
    await expectLater(
      parties.correctLedgerEntry(
        entryId: entries.first.id!,
        correctedAmount: '40',
        partyOwesUs: false,
        reason: 'Do not re-correct generated adjustment',
      ),
      throwsArgumentError,
    );
    final history = await parties.correctionHistory(entryId);
    expect(history, hasLength(1));
    expect(history.single['previous_value'], 50000);
    expect(history.single['corrected_value'], 45000);

    await database.close();
    await directory.delete(recursive: true);
  });

  test('corrections reject missing reason, unchanged and invalid targets', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_trader_correction_validation_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final parties = PartyRepository(database);
    final sales = SaleRepository(database);
    final customerId = await parties.addParty(
      name: 'Validation customer',
      category: 'Customer',
    );
    final saleId = await sales.saveSale(
      partyId: customerId,
      buyer: 'Validation customer',
      variety: 'IRRI-6',
      quantity: '1',
      unit: 'Maund',
      rate: '1000',
    );
    await expectLater(
      sales.correctTotal(
        saleId: saleId,
        correctedAmount: '1000',
        reason: ' ',
      ),
      throwsArgumentError,
    );
    await expectLater(
      sales.correctTotal(
        saleId: saleId,
        correctedAmount: '0',
        reason: 'Void not supported',
      ),
      throwsArgumentError,
    );
    final db = await database.database;
    await expectLater(
      db.insert('trader_record_corrections', {
        'record_type': 'sale',
        'record_id': 999999,
        'previous_value': 100,
        'corrected_value': 200,
        'delta': 100,
        'reason': 'Missing sale',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }),
      throwsA(anything),
    );
    expect(await parties.getBalancePaisa(customerId), 100000);
    expect(await sales.correctionHistory(saleId), isEmpty);

    await database.close();
    await directory.delete(recursive: true);
  });
}
