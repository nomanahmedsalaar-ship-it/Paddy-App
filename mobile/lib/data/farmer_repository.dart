import 'local_database.dart';
import 'farmer_record.dart';
import 'farm_activity_record.dart';
import 'farm_harvest_record.dart';
import 'purchase_record.dart';

class FarmerRepository {
  FarmerRepository(this._database);

  final LocalDatabase _database;

  Future<int> saveProfile({
    required String name,
    String phone = '',
    String village = '',
  }) async {
    if (name.trim().isEmpty) throw ArgumentError('Farmer name is required.');
    final db = await _database.database;
    return db.transaction((txn) async {
      final existing = await txn.query('farmer_profiles', limit: 1);
      final values = <String, Object?>{
        'name': name.trim(),
        'phone': phone.trim(),
        'village': village.trim(),
      };
      if (existing.isEmpty) {
        values['created_at'] = DateTime.now().toUtc().toIso8601String();
        return txn.insert('farmer_profiles', values);
      }
      final id = existing.first['id'] as int;
      await txn.update(
        'farmer_profiles',
        values,
        where: 'id = ?',
        whereArgs: [id],
      );
      return id;
    });
  }

  Future<FarmerProfile?> getProfile() async {
    final db = await _database.database;
    final rows = await db.query('farmer_profiles', limit: 1);
    return rows.isEmpty ? null : FarmerProfile.fromMap(rows.first);
  }

  Future<int> addField({
    required String name,
    required String area,
    required String areaUnit,
    required String landStatus,
    String location = '',
  }) async {
    if (name.trim().isEmpty) throw ArgumentError('Field name is required.');
    final areaMilli = _parseArea(area);
    if (areaMilli == null || areaMilli <= 0) {
      throw ArgumentError('Area must be positive with at most 3 decimals.');
    }
    if (!['Acre', 'Hectare'].contains(areaUnit)) {
      throw ArgumentError('Unsupported land area unit.');
    }
    if (!['Owned', 'Rented', 'Shared', 'Other'].contains(landStatus)) {
      throw ArgumentError('Unsupported land status.');
    }
    final db = await _database.database;
    final profiles = await db.query('farmer_profiles', columns: ['id'], limit: 1);
    if (profiles.isEmpty) {
      throw ArgumentError('Pehle farmer profile save karein.');
    }
    return db.insert('farm_fields', {
      'name': name.trim(),
      'area_milli': areaMilli,
      'area_unit': areaUnit,
      'land_status': landStatus,
      'location': location.trim(),
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<List<FarmField>> listFields() async {
    final db = await _database.database;
    final rows = await db.query('farm_fields', orderBy: 'id DESC');
    return rows.map(FarmField.fromMap).toList(growable: false);
  }

  Future<int> addSeason({
    required int fieldId,
    required String crop,
    String variety = '',
    required String season,
    String sowingDate = '',
    String expectedHarvestDate = '',
  }) async {
    if (crop.trim().isEmpty || season.trim().isEmpty) {
      throw ArgumentError('Crop and season are required.');
    }
    if (!_isOptionalDate(sowingDate) || !_isOptionalDate(expectedHarvestDate)) {
      throw ArgumentError('Date YYYY-MM-DD format mein likhein.');
    }
    final db = await _database.database;
    final fields = await db.query(
      'farm_fields',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [fieldId],
      limit: 1,
    );
    if (fields.isEmpty) throw ArgumentError('Selected field does not exist.');
    return db.insert('crop_seasons', {
      'field_id': fieldId,
      'crop': crop.trim(),
      'variety': variety.trim(),
      'season': season.trim(),
      'sowing_date': sowingDate.trim(),
      'expected_harvest_date': expectedHarvestDate.trim(),
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<List<CropSeason>> listSeasons({int? fieldId}) async {
    final db = await _database.database;
    final rows = await db.query(
      'crop_seasons',
      where: fieldId == null ? null : 'field_id = ?',
      whereArgs: fieldId == null ? null : [fieldId],
      orderBy: 'id DESC',
    );
    return rows.map(CropSeason.fromMap).toList(growable: false);
  }


  Future<int> addActivity({
    required int seasonId,
    required String activityType,
    required String description,
    required String amount,
    String quantity = '',
    String unit = '',
    String occurredOn = '',
  }) async {
    const allowedTypes = {
      'Land preparation', 'Seed', 'Fertilizer', 'Spray',
      'Irrigation', 'Labour', 'Machinery', 'Transport', 'Other',
    };
    if (!allowedTypes.contains(activityType)) {
      throw ArgumentError('Activity type select karein.');
    }
    if (description.trim().isEmpty) {
      throw ArgumentError('Activity ki tafseel zaroor likhein.');
    }
    final amountPaisa = parseScaledNumber(amount, scale: 2);
    if (amountPaisa == null) {
      throw ArgumentError('Kharcha 2 decimal places tak likhein.');
    }
    final quantityInput = quantity.trim();
    final quantityMilli = quantityInput.isEmpty
        ? null
        : parseScaledNumber(quantityInput, scale: 3);
    if (quantityInput.isNotEmpty &&
        (quantityMilli == null || quantityMilli <= 0)) {
      throw ArgumentError('Quantity positive ho aur 3 decimals se zyada na ho.');
    }
    if (quantityMilli != null && unit.trim().isEmpty) {
      throw ArgumentError('Quantity ke saath unit bhi select karein.');
    }
    final date = occurredOn.trim().isEmpty
        ? DateTime.now().toUtc().toIso8601String().substring(0, 10)
        : occurredOn.trim();
    if (!_isOptionalDate(date) || date.isEmpty) {
      throw ArgumentError('Date YYYY-MM-DD format mein likhein.');
    }
    final db = await _database.database;
    return db.transaction((txn) async {
      final seasons = await txn.query(
        'crop_seasons',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [seasonId],
        limit: 1,
      );
      if (seasons.isEmpty) throw ArgumentError('Crop season does not exist.');
      return txn.insert('farm_activities', {
        'season_id': seasonId,
        'activity_type': activityType,
        'description': description.trim(),
        'quantity_milli': quantityMilli,
        'unit': unit.trim(),
        'amount_paisa': amountPaisa,
        'occurred_on': date,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    });
  }

  Future<List<FarmActivity>> listActivities(int seasonId) async {
    final db = await _database.database;
    final rows = await db.rawQuery(
      'SELECT a.*, '
      '(a.amount_paisa + COALESCE(SUM(c.delta_paisa), 0)) AS effective_amount_paisa, '
      'COUNT(c.id) AS correction_count '
      'FROM farm_activities a '
      'LEFT JOIN farm_activity_corrections c ON c.activity_id = a.id '
      'WHERE a.season_id = ? '
      'GROUP BY a.id ORDER BY a.occurred_on DESC, a.id DESC',
      [seasonId],
    );
    return rows.map(FarmActivity.fromMap).toList(growable: false);
  }

  Future<List<FarmExpenseBreakdownLine>> getSeasonExpenseBreakdown(
    int seasonId,
  ) async {
    final db = await _database.database;
    final rows = await db.rawQuery(
      'SELECT activity_type, COALESCE(SUM(effective_amount), 0) AS total, '
      'COUNT(*) AS entry_count FROM ('
      'SELECT a.id, a.activity_type, '
      'a.amount_paisa + COALESCE(SUM(c.delta_paisa), 0) AS effective_amount '
      'FROM farm_activities a '
      'LEFT JOIN farm_activity_corrections c ON c.activity_id = a.id '
      'WHERE a.season_id = ? GROUP BY a.id'
      ') GROUP BY activity_type ORDER BY total DESC, activity_type ASC',
      [seasonId],
    );
    return rows.map((row) => FarmExpenseBreakdownLine(
      activityType: row['activity_type'] as String,
      amountPaisa: (row['total'] as int?) ?? 0,
      entryCount: row['entry_count'] as int,
    )).toList(growable: false);
  }

  Future<int> getSeasonExpensePaisa(int seasonId) async {
    final db = await _database.database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(a.amount_paisa + COALESCE(('
      'SELECT SUM(c.delta_paisa) FROM farm_activity_corrections c '
      'WHERE c.activity_id = a.id), 0)), 0) AS total '
      'FROM farm_activities a WHERE a.season_id = ?',
      [seasonId],
    );
    return (rows.first['total'] as int?) ?? 0;
  }

  Future<int> correctActivityAmount({
    required int activityId,
    required String correctedAmount,
    required String reason,
  }) async {
    final correctedPaisa = parseScaledNumber(correctedAmount, scale: 2);
    if (correctedPaisa == null) {
      throw ArgumentError('Naya kharcha 2 decimal places tak likhein.');
    }
    if (reason.trim().isEmpty) {
      throw ArgumentError('Correction ki wajah zaroor likhein.');
    }
    final db = await _database.database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'farm_activities',
        columns: ['id', 'amount_paisa'],
        where: 'id = ?',
        whereArgs: [activityId],
        limit: 1,
      );
      if (rows.isEmpty) throw ArgumentError('Activity record nahi mila.');
      final originalPaisa = rows.first['amount_paisa'] as int;
      final corrections = await txn.rawQuery(
        'SELECT COALESCE(SUM(delta_paisa), 0) AS delta '
        'FROM farm_activity_corrections WHERE activity_id = ?',
        [activityId],
      );
      final previousPaisa = originalPaisa + ((corrections.first['delta'] as int?) ?? 0);
      if (correctedPaisa == previousPaisa) {
        throw ArgumentError('Naya amount pehle wale amount jaisa hai.');
      }
      final delta = correctedPaisa - previousPaisa;
      return txn.insert('farm_activity_corrections', {
        'activity_id': activityId,
        'previous_amount_paisa': previousPaisa,
        'corrected_amount_paisa': correctedPaisa,
        'delta_paisa': delta,
        'reason': reason.trim(),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    });
  }

  Future<List<FarmActivityCorrection>> listActivityCorrections(
    int activityId,
  ) async {
    final db = await _database.database;
    final rows = await db.query(
      'farm_activity_corrections',
      where: 'activity_id = ?',
      whereArgs: [activityId],
      orderBy: 'id DESC',
    );
    return rows.map(FarmActivityCorrection.fromMap).toList(growable: false);
  }

  Future<int> addHarvest({
    required int seasonId,
    required String quantity,
    required String unit,
    String quality = '',
    String notes = '',
    String harvestedOn = '',
  }) async {
    const allowedUnits = {'Maund', 'Kg', 'Bora'};
    final quantityMilli = parseScaledNumber(quantity, scale: 3);
    if (quantityMilli == null || quantityMilli <= 0) {
      throw ArgumentError('Paidawar ki quantity positive ho aur 3 decimals tak ho.');
    }
    if (!allowedUnits.contains(unit)) {
      throw ArgumentError('Maund, Kg ya Bora unit select karein.');
    }
    final date = harvestedOn.trim().isEmpty
        ? DateTime.now().toUtc().toIso8601String().substring(0, 10)
        : harvestedOn.trim();
    if (!_isOptionalDate(date) || date.isEmpty) {
      throw ArgumentError('Harvest date YYYY-MM-DD format mein likhein.');
    }
    final db = await _database.database;
    return db.transaction((txn) async {
      final seasons = await txn.query(
        'crop_seasons',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [seasonId],
        limit: 1,
      );
      if (seasons.isEmpty) throw ArgumentError('Crop season does not exist.');
      return txn.insert('farm_harvests', {
        'season_id': seasonId,
        'quantity_milli': quantityMilli,
        'unit': unit,
        'quality': quality.trim(),
        'notes': notes.trim(),
        'harvested_on': date,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    });
  }

  Future<List<HarvestRecord>> listHarvests(int seasonId) async {
    final db = await _database.database;
    final rows = await db.rawQuery(
      'SELECT h.*, h.quantity_milli + COALESCE(SUM(c.delta), 0) '
      'AS effective_quantity_milli, COUNT(c.id) AS correction_count '
      'FROM farm_harvests h LEFT JOIN farm_record_corrections c '
      "ON c.record_type = 'harvest' AND c.record_id = h.id "
      'WHERE h.season_id = ? GROUP BY h.id '
      'ORDER BY h.harvested_on DESC, h.id DESC',
      [seasonId],
    );
    return rows.map(HarvestRecord.fromMap).toList(growable: false);
  }

  Future<int> addFarmIncome({
    required int seasonId,
    int? harvestId,
    String buyer = '',
    required String description,
    required String amount,
    String quantity = '',
    String unit = '',
    String saleOn = '',
  }) async {
    if (description.trim().isEmpty) {
      throw ArgumentError('Income ki tafseel zaroor likhein.');
    }
    final amountPaisa = parseScaledNumber(amount, scale: 2);
    if (amountPaisa == null || amountPaisa <= 0) {
      throw ArgumentError('Income amount zero se zyada aur 2 decimals tak ho.');
    }
    final quantityInput = quantity.trim();
    final quantityMilli = quantityInput.isEmpty
        ? null
        : parseScaledNumber(quantityInput, scale: 3);
    if (quantityInput.isNotEmpty &&
        (quantityMilli == null || quantityMilli <= 0)) {
      throw ArgumentError('Sold quantity positive ho aur 3 decimals tak ho.');
    }
    if (quantityMilli != null && !{'Maund', 'Kg', 'Bora'}.contains(unit)) {
      throw ArgumentError('Sold quantity ki unit select karein.');
    }
    final date = saleOn.trim().isEmpty
        ? DateTime.now().toUtc().toIso8601String().substring(0, 10)
        : saleOn.trim();
    if (!_isOptionalDate(date) || date.isEmpty) {
      throw ArgumentError('Income date YYYY-MM-DD format mein likhein.');
    }
    final db = await _database.database;
    return db.transaction((txn) async {
      final seasons = await txn.query(
        'crop_seasons',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [seasonId],
        limit: 1,
      );
      if (seasons.isEmpty) throw ArgumentError('Crop season does not exist.');
      if (harvestId != null) {
        final harvests = await txn.query(
          'farm_harvests',
          columns: ['id'],
          where: 'id = ? AND season_id = ?',
          whereArgs: [harvestId, seasonId],
          limit: 1,
        );
        if (harvests.isEmpty) {
          throw ArgumentError('Selected harvest does not belong to this season.');
        }
      }
      return txn.insert('farm_income', {
        'season_id': seasonId,
        'harvest_id': harvestId,
        'buyer': buyer.trim(),
        'description': description.trim(),
        'amount_paisa': amountPaisa,
        'quantity_milli': quantityMilli,
        'unit': quantityMilli == null ? '' : unit,
        'sale_on': date,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    });
  }

  Future<List<FarmIncomeRecord>> listFarmIncome(int seasonId) async {
    final db = await _database.database;
    final rows = await db.rawQuery(
      'SELECT i.*, i.amount_paisa + COALESCE(SUM(c.delta), 0) '
      'AS effective_amount_paisa, COUNT(c.id) AS correction_count '
      'FROM farm_income i LEFT JOIN farm_record_corrections c '
      "ON c.record_type = 'income' AND c.record_id = i.id "
      'WHERE i.season_id = ? GROUP BY i.id '
      'ORDER BY i.sale_on DESC, i.id DESC',
      [seasonId],
    );
    return rows.map(FarmIncomeRecord.fromMap).toList(growable: false);
  }

  Future<int> correctHarvestQuantity({
    required int harvestId,
    required String correctedQuantity,
    required String reason,
  }) async {
    final value = parseScaledNumber(correctedQuantity, scale: 3);
    if (value == null || value < 0) {
      throw ArgumentError('Corrected harvest quantity zero ya positive, 3 decimals tak ho.');
    }
    return _correctFarmRecord(
      recordType: 'harvest',
      recordId: harvestId,
      correctedValue: value,
      reason: reason,
    );
  }

  Future<int> correctFarmIncomeAmount({
    required int incomeId,
    required String correctedAmount,
    required String reason,
  }) async {
    final value = parseScaledNumber(correctedAmount, scale: 2);
    if (value == null || value < 0) {
      throw ArgumentError('Corrected income zero ya positive, 2 decimals tak ho.');
    }
    return _correctFarmRecord(
      recordType: 'income',
      recordId: incomeId,
      correctedValue: value,
      reason: reason,
    );
  }

  Future<int> _correctFarmRecord({
    required String recordType,
    required int recordId,
    required int correctedValue,
    required String reason,
  }) async {
    if (reason.trim().isEmpty) {
      throw ArgumentError('Correction ki wajah zaroor likhein.');
    }
    final db = await _database.database;
    return db.transaction((txn) async {
      final table = recordType == 'harvest' ? 'farm_harvests' : 'farm_income';
      final column = recordType == 'harvest' ? 'quantity_milli' : 'amount_paisa';
      final rows = await txn.query(
        table,
        columns: [column],
        where: 'id = ?',
        whereArgs: [recordId],
        limit: 1,
      );
      if (rows.isEmpty) throw ArgumentError('Farm record nahi mila.');
      final original = rows.first[column] as int;
      final corrections = await txn.rawQuery(
        'SELECT COALESCE(SUM(delta), 0) AS total FROM farm_record_corrections '
        'WHERE record_type = ? AND record_id = ?',
        [recordType, recordId],
      );
      final previous = original + ((corrections.first['total'] as int?) ?? 0);
      if (previous == correctedValue) {
        throw ArgumentError('Naya amount pehle wale amount jaisa hai.');
      }
      return txn.insert('farm_record_corrections', {
        'record_type': recordType,
        'record_id': recordId,
        'previous_value': previous,
        'corrected_value': correctedValue,
        'delta': correctedValue - previous,
        'reason': reason.trim(),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    });
  }

  Future<List<FarmRecordCorrection>> listFarmRecordCorrections({
    required String recordType,
    required int recordId,
  }) async {
    if (!{'harvest', 'income'}.contains(recordType)) {
      throw ArgumentError('Unsupported farm record type.');
    }
    final db = await _database.database;
    final rows = await db.query(
      'farm_record_corrections',
      where: 'record_type = ? AND record_id = ?',
      whereArgs: [recordType, recordId],
      orderBy: 'id DESC',
    );
    return rows.map(FarmRecordCorrection.fromMap).toList(growable: false);
  }

  Future<FarmSeasonFinancialSummary> getSeasonFinancialSummary(
    int seasonId,
  ) async {
    final db = await _database.database;
    final expenses = await db.rawQuery(
      'SELECT COALESCE(SUM(a.amount_paisa + COALESCE(('
      'SELECT SUM(c.delta_paisa) FROM farm_activity_corrections c '
      'WHERE c.activity_id = a.id), 0)), 0) AS total '
      'FROM farm_activities a WHERE a.season_id = ?',
      [seasonId],
    );
    final income = await db.rawQuery(
      'SELECT COALESCE(SUM(i.amount_paisa + COALESCE(('
      'SELECT SUM(c.delta) FROM farm_record_corrections c '
      "WHERE c.record_type = 'income' AND c.record_id = i.id), 0)), 0) AS total '
      'FROM farm_income i WHERE i.season_id = ?'
    );
    /* legacy income aggregate replaced */
    final incomeUnused = await db.rawQuery(
      'SELECT COALESCE(SUM(amount_paisa), 0) AS total '
      'FROM farm_income WHERE season_id = ?',
      [seasonId],
    );
    final area = await db.rawQuery(
      'SELECT f.area_milli, f.area_unit '
      'FROM crop_seasons s '
      'JOIN farm_fields f ON f.id = s.field_id '
      'WHERE s.id = ? LIMIT 1',
      [seasonId],
    );
    if (area.isEmpty) throw ArgumentError('Crop season does not exist.');
    return FarmSeasonFinancialSummary(
      expensePaisa: (expenses.first['total'] as int?) ?? 0,
      incomePaisa: (income.first['total'] as int?) ?? 0,
      areaMilli: area.first['area_milli'] as int,
      areaUnit: area.first['area_unit'] as String,
    );
  }

  Future<FarmSeasonYieldSummary> getSeasonYieldSummary(
    int seasonId,
  ) async {
    final db = await _database.database;
    final seasonRows = await db.rawQuery(
      'SELECT f.area_milli, f.area_unit '
      'FROM crop_seasons s '
      'JOIN farm_fields f ON f.id = s.field_id '
      'WHERE s.id = ? LIMIT 1',
      [seasonId],
    );
    if (seasonRows.isEmpty) {
      throw ArgumentError('Crop season does not exist.');
    }
    final areaMilli = seasonRows.first['area_milli'] as int;
    final areaUnit = seasonRows.first['area_unit'] as String;
    final rows = await db.rawQuery(
      'SELECT h.unit, SUM(h.quantity_milli + COALESCE(('
      'SELECT SUM(c.delta) FROM farm_record_corrections c '
      "WHERE c.record_type = 'harvest' AND c.record_id = h.id), 0)) "
      'AS total_quantity FROM farm_harvests h '
      'WHERE h.season_id = ? GROUP BY h.unit ORDER BY h.unit',
      [seasonId],
    );
    final lines = rows.map((row) {
      final total = (row['total_quantity'] as int?) ?? 0;
      return FarmSeasonYieldLine(
        unit: row['unit'] as String,
        totalQuantityMilli: total,
        yieldPerAreaMilli: ((total * 2000) + areaMilli) ~/ (areaMilli * 2),
      );
    }).toList(growable: false);
    return FarmSeasonYieldSummary(
      areaMilli: areaMilli,
      areaUnit: areaUnit,
      lines: lines,
    );
  }

  bool _isOptionalDate(String value) {
    final input = value.trim();
    if (input.isEmpty) return true;
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(input)) return false;
    final parsed = DateTime.tryParse(input);
    return parsed != null && parsed.toIso8601String().startsWith(input);
  }

  int? _parseArea(String value) {
    final input = value.trim();
    if (!RegExp(r'^\d+(?:\.\d{1,3})?$').hasMatch(input)) return null;
    final parts = input.split('.');
    final whole = int.tryParse(parts.first);
    final fraction = int.tryParse(
      (parts.length == 2 ? parts[1] : '').padRight(3, '0'),
    );
    if (whole == null || fraction == null) return null;
    return whole * 1000 + fraction;
  }
}
