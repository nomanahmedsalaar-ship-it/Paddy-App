import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:paddy_app/data/farmer_repository.dart';
import 'package:paddy_app/data/local_database.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('harvest and income corrections preserve originals and update summaries', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_farm_record_correction_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final repository = FarmerRepository(database);

    await repository.saveProfile(name: 'Farm correction test');
    final fieldId = await repository.addField(
      name: 'Field A',
      area: '2',
      areaUnit: 'Acre',
      landStatus: 'Owned',
    );
    final seasonId = await repository.addSeason(
      fieldId: fieldId,
      crop: 'Chawal',
      season: 'Kharif 2027',
    );
    final harvestId = await repository.addHarvest(
      seasonId: seasonId,
      quantity: '40',
      unit: 'Maund',
    );
    final incomeId = await repository.addFarmIncome(
      seasonId: seasonId,
      harvestId: harvestId,
      description: 'Paddy sale',
      amount: '100000',
    );

    await repository.correctHarvestQuantity(
      harvestId: harvestId,
      correctedQuantity: '35',
      reason: 'Weighbridge slip correction',
    );
    await repository.correctHarvestQuantity(
      harvestId: harvestId,
      correctedQuantity: '36.250',
      reason: 'Final verified weight',
    );
    await repository.correctFarmIncomeAmount(
      incomeId: incomeId,
      correctedAmount: '97500',
      reason: 'Deduct moisture adjustment',
    );

    final harvest = (await repository.listHarvests(seasonId)).single;
    expect(harvest.quantityMilli, 40000);
    expect(harvest.effectiveQuantityMilli, 36250);
    expect(harvest.correctionCount, 2);

    final income = (await repository.listFarmIncome(seasonId)).single;
    expect(income.amountPaisa, 10000000);
    expect(income.effectiveAmountPaisa, 9750000);
    expect(income.correctionCount, 1);

    final harvestHistory = await repository.listFarmRecordCorrections(
      recordType: 'harvest',
      recordId: harvestId,
    );
    expect(harvestHistory, hasLength(2));
    expect(harvestHistory.first.previousValue, 35000);
    expect(harvestHistory.first.correctedValue, 36250);
    expect(harvestHistory.first.reason, 'Final verified weight');

    final incomeHistory = await repository.listFarmRecordCorrections(
      recordType: 'income',
      recordId: incomeId,
    );
    expect(incomeHistory, hasLength(1));
    expect(incomeHistory.single.previousValue, 10000000);
    expect(incomeHistory.single.correctedValue, 9750000);

    final yieldSummary = await repository.getSeasonYieldSummary(seasonId);
    expect(yieldSummary.lines.single.totalQuantityMilli, 36250);
    expect(yieldSummary.lines.single.yieldPerAreaMilli, 18125);

    final financial = await repository.getSeasonFinancialSummary(seasonId);
    expect(financial.incomePaisa, 9750000);

    final db = await database.database;
    final originalHarvest = await db.query(
      'farm_harvests',
      columns: ['quantity_milli'],
      where: 'id = ?',
      whereArgs: [harvestId],
    );
    final originalIncome = await db.query(
      'farm_income',
      columns: ['amount_paisa'],
      where: 'id = ?',
      whereArgs: [incomeId],
    );
    expect(originalHarvest.single['quantity_milli'], 40000);
    expect(originalIncome.single['amount_paisa'], 10000000);

    final correctionId = harvestHistory.first.id;
    await expectLater(
      db.update(
        'farm_record_corrections',
        {'reason': 'tampered'},
        where: 'id = ?',
        whereArgs: [correctionId],
      ),
      throwsA(anything),
    );
    await expectLater(
      db.delete(
        'farm_record_corrections',
        where: 'id = ?',
        whereArgs: [correctionId],
      ),
      throwsA(anything),
    );

    await expectLater(
      db.insert('farm_record_corrections', {
        'record_type': 'harvest',
        'record_id': 999999,
        'previous_value': 1,
        'corrected_value': 2,
        'delta': 1,
        'reason': 'Invalid target test',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }),
      throwsA(anything),
    );
    await expectLater(
      db.delete('farm_harvests', where: 'id = ?', whereArgs: [harvestId]),
      throwsA(anything),
    );
    await expectLater(
      db.delete('farm_income', where: 'id = ?', whereArgs: [incomeId]),
      throwsA(anything),
    );

    await database.close();
    await directory.delete(recursive: true);
  });

  test('farm record corrections require a reason and reject unchanged values', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_farm_record_validation_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final repository = FarmerRepository(database);

    await repository.saveProfile(name: 'Farm correction validation');
    final fieldId = await repository.addField(
      name: 'Field A',
      area: '1',
      areaUnit: 'Acre',
      landStatus: 'Owned',
    );
    final seasonId = await repository.addSeason(
      fieldId: fieldId,
      crop: 'Chawal',
      season: 'Kharif 2027',
    );
    final harvestId = await repository.addHarvest(
      seasonId: seasonId,
      quantity: '10',
      unit: 'Maund',
    );

    await expectLater(
      repository.correctHarvestQuantity(
        harvestId: harvestId,
        correctedQuantity: '9',
        reason: ' ',
      ),
      throwsArgumentError,
    );
    await expectLater(
      repository.correctHarvestQuantity(
        harvestId: harvestId,
        correctedQuantity: '10',
        reason: 'No change',
      ),
      throwsArgumentError,
    );
    await expectLater(
      repository.correctFarmIncomeAmount(
        incomeId: 999,
        correctedAmount: '0',
        reason: 'Missing record',
      ),
      throwsArgumentError,
    );
    expect(
      await repository.listFarmRecordCorrections(
        recordType: 'harvest',
        recordId: harvestId,
      ),
      isEmpty,
    );

    await database.close();
    await directory.delete(recursive: true);
  });
}
