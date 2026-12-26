import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:paddy_app/data/farmer_repository.dart';
import 'package:paddy_app/data/local_database.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('season expense breakdown groups exact paisa totals by category', () async {
    final directory = await Directory.systemTemp.createTemp('paddy_expense_breakdown_');
    final database = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/paddy_test.db',
    );
    final repository = FarmerRepository(database);

    await repository.saveProfile(name: 'Expense Test');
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

    await repository.addActivity(
      seasonId: seasonId,
      activityType: 'Irrigation',
      description: 'Diesel',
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

    final lines = await repository.getSeasonExpenseBreakdown(seasonId);
    expect(lines, hasLength(2));
    expect(lines.first.activityType, 'Irrigation');
    expect(lines.first.amountPaisa, 150075);
    expect(lines.first.entryCount, 2);
    expect(lines.last.activityType, 'Seed');
    expect(lines.last.amountPaisa, 50000);
    expect(lines.last.entryCount, 1);
    expect(await repository.getSeasonExpensePaisa(seasonId), 200075);

    await repository.close();
    await directory.delete(recursive: true);
  });
}
