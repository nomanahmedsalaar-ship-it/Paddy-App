import 'local_database.dart';
import 'farmer_record.dart';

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

  bool _isOptionalDate(String value) {
    final input = value.trim();
    if (input.isEmpty) return true;
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}.hasMatch(input)) return false;
    final parsed = DateTime.tryParse(input);
    return parsed != null && parsed.toIso8601String().startsWith(input);
  }

  int? _parseArea(String value) {
    final input = value.trim();
    if (!RegExp(r'^\d+(?:\.\d{1,3})?.hasMatch(input)) return null;
    final parts = input.split('.');
    final whole = int.tryParse(parts.first);
    final fraction = int.tryParse(
      (parts.length == 2 ? parts[1] : '').padRight(3, '0'),
    );
    if (whole == null || fraction == null) return null;
    return whole * 1000 + fraction;
  }
}
).hasMatch(input)) return false;
    final parsed = DateTime.tryParse(input);
    return parsed != null && parsed.toIso8601String().startsWith(input);
  }

  int? _parseArea(String value) {
    final input = value.trim();
    if (!RegExp(r'^\\d+(?:\\.\\d{1,3})?$').hasMatch(input)) return null;
    final parts = input.split('.');
    final whole = int.tryParse(parts.first);
    final fraction = int.tryParse(
      (parts.length == 2 ? parts[1] : '').padRight(3, '0'),
    );
    if (whole == null || fraction == null) return null;
    return whole * 1000 + fraction;
  }
}
).hasMatch(input)) return null;
    final parts = input.split('.');
    final whole = int.tryParse(parts.first);
    final fraction = int.tryParse(
      (parts.length == 2 ? parts[1] : '').padRight(3, '0'),
    );
    if (whole == null || fraction == null) return null;
    return whole * 1000 + fraction;
  }
}
).hasMatch(input)) return false;
    final parsed = DateTime.tryParse(input);
    return parsed != null && parsed.toIso8601String().startsWith(input);
  }

  int? _parseArea(String value) {
    final input = value.trim();
    if (!RegExp(r'^\\d+(?:\\.\\d{1,3})?$').hasMatch(input)) return null;
    final parts = input.split('.');
    final whole = int.tryParse(parts.first);
    final fraction = int.tryParse(
      (parts.length == 2 ? parts[1] : '').padRight(3, '0'),
    );
    if (whole == null || fraction == null) return null;
    return whole * 1000 + fraction;
  }
}
