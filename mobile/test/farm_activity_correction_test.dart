import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:paddy_app/data/farmer_repository.dart';
import 'package:paddy_app/data/local_database.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('expense corrections append audit history and update all totals', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_activity_correction_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final repository = FarmerRepository(database);

    await repository.saveProfile(name: 'Correction Test');
    final fieldId = await repository.addField(
      name: 'Field A',
      area: '4',
      areaUnit: 'Acre',
      landStatus: 'Owned',
    );
    final seasonId = await repository.addSeason(
      fieldId: fieldId,
      crop: 'Chawal',
      season: 'Kharif 2027',
    );
    final firstId = await repository.addActivity(
      seasonId: seasonId,
      activityType: 'Irrigation',
      description: 'Tube-well diesel',
      amount: '1200.50',
    );
    await repository.addActivity(
      seasonId: seasonId,
      activityType: 'Irrigation',
      description: 'Operator',
      amount: '300.25',
    );
    await repository.addActivity(
      seasonId: seasonId,
      activityType: 'Seed',
      description: 'Seed purchase',
      amount: '500',
    );

    final firstCorrectionId = await repository.correctActivityAmount(
      activityId: firstId,
      correctedAmount: '1000',
      reason: 'Original receipt included a duplicate item',
    );
    final secondCorrectionId = await repository.correctActivityAmount(
      activityId: firstId,
      correctedAmount: '1100',
      reason: 'Verified final receipt',
    );
    expect(firstCorrectionId, greaterThan(0));
    expect(secondCorrectionId, greaterThan(firstCorrectionId));

    final activities = await repository.listActivities(seasonId);
    final corrected = activities.singleWhere((item) => item.id == firstId);
    expect(corrected.amountPaisa, 120050);
    expect(corrected.currentAmountPaisa, 110000);
    expect(corrected.correctionCount, 2);

    final history = await repository.listActivityCorrections(firstId);
    expect(history, hasLength(2));
    expect(history.first.previousAmountPaisa, 100000);
    expect(history.first.correctedAmountPaisa, 110000);
    expect(history.first.reason, 'Verified final receipt');
    expect(history.last.previousAmountPaisa, 120050);
    expect(history.last.correctedAmountPaisa, 100000);

    final breakdown = await repository.getSeasonExpenseBreakdown(seasonId);
    final irrigation = breakdown.singleWhere((line) => line.activityType == 'Irrigation');
    final seed = breakdown.singleWhere((line) => line.activityType == 'Seed');
    expect(irrigation.amountPaisa, 140025);
    expect(irrigation.entryCount, 2);
    expect(seed.amountPaisa, 50000);
    expect(await repository.getSeasonExpensePaisa(seasonId), 190025);
    expect((await repository.getSeasonFinancialSummary(seasonId)).expensePaisa, 190025);

    final db = await database.database;
    final original = await db.query(
      'farm_activities',
      columns: ['amount_paisa'],
      where: 'id = ?',
      whereArgs: [firstId],
    );
    expect(original.single['amount_paisa'], 120050);

    await expectLater(
      db.update(
        'farm_activity_corrections',
        {'reason': 'tampered'},
        where: 'id = ?',
        whereArgs: [firstCorrectionId],
      ),
      throwsA(anything),
    );
    await expectLater(
      db.delete(
        'farm_activity_corrections',
        where: 'id = ?',
        whereArgs: [firstCorrectionId],
      ),
      throwsA(anything),
    );

    await database.close();
    await directory.delete(recursive: true);
  });

  test('expense correction requires a reason and rejects unchanged amounts', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_activity_correction_validation_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final repository = FarmerRepository(database);

    await repository.saveProfile(name: 'Validation Test');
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
    final activityId = await repository.addActivity(
      seasonId: seasonId,
      activityType: 'Seed',
      description: 'Seed',
      amount: '100',
    );

    await expectLater(
      repository.correctActivityAmount(
        activityId: activityId,
        correctedAmount: '90',
        reason: '  ',
      ),
      throwsArgumentError,
    );
    await expectLater(
      repository.correctActivityAmount(
        activityId: activityId,
        correctedAmount: '100',
        reason: 'No change',
      ),
      throwsArgumentError,
    );
    await expectLater(
      repository.correctActivityAmount(
        activityId: activityId,
        correctedAmount: '-1',
        reason: 'Invalid negative',
      ),
      throwsArgumentError,
    );
    expect(await repository.listActivityCorrections(activityId), isEmpty);
    expect(await repository.getSeasonExpensePaisa(seasonId), 10000);

    await database.close();
    await directory.delete(recursive: true);
  });
}
