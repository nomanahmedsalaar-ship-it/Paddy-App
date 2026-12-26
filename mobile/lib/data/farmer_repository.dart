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
    final rows = await db.query(
      'farm_activities',
      where: 'season_id = ?',
      whereArgs: [seasonId],
      orderBy: 'occurred_on DESC, id DESC',
    );
    return rows.map(FarmActivity.fromMap).toList(growable: false);
  }

  Future<List<FarmExpenseBreakdownLine>> getSeasonExpenseBreakdown(
    int seasonId,
  ) async {
    final db = await _database.database;
    final rows = await db.rawQuery(
      'SELECT activity_type, COALESCE(SUM(amount_paisa), 0) AS total, '
      'COUNT(*) AS entry_count FROM farm_activities '
      'WHERE season_id = ? GROUP BY activity_type '
      'ORDER BY total DESC, activity_type ASC',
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
      'SELECT COALESCE(SUM(amount_paisa), 0) AS total '
      'FROM farm_activities WHERE season_id = ?',
      [seasonId],
    );
    return (rows.first['total'] as int?) ?? 0;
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
    final rows = await db.query(
      'farm_harvests',
      where: 'season_id = ?',
      whereArgs: [seasonId],
      orderBy: 'harvested_on DESC, id DESC',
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
    final rows = await db.query(
      'farm_income',
      where: 'season_id = ?',
      whereArgs: [seasonId],
      orderBy: 'sale_on DESC, id DESC',
    );
    return rows.map(FarmIncomeRecord.fromMap).toList(growable: false);
  }

  Future<FarmSeasonFinancialSummary> getSeasonFinancialSummary(
    int seasonId,
  ) async {
    final db = await _database.database;
    final expenses = await db.rawQuery(
      'SELECT COALESCE(SUM(amount_paisa), 0) AS total '
      'FROM farm_activities WHERE season_id = ?',
      [seasonId],
    );
    final income = await db.rawQuery(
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
      'SELECT unit, SUM(quantity_milli) AS total_quantity '
      'FROM farm_harvests WHERE season_id = ? '
      'GROUP BY unit ORDER BY unit',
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
