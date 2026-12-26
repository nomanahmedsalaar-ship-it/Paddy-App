import 'local_database.dart';
import 'purchase_record.dart';
import 'stock_movement_record.dart';

class StockMovementRepository {
  StockMovementRepository(this._database);

  final LocalDatabase _database;

  Future<int> addMovement({
    required String variety,
    required String unit,
    required String movementType,
    required String quantity,
    required String reason,
  }) async {
    final normalizedVariety = variety.trim();
    final normalizedReason = reason.trim();
    final milli = parseScaledNumber(quantity.trim(), scale: 3);
    if (normalizedVariety.isEmpty || normalizedReason.isEmpty) {
      throw ArgumentError('Variety and reason are required.');
    }
    if (milli == null || milli <= 0) {
      throw ArgumentError('Quantity must be a positive number with up to 3 decimals.');
    }
    if (!['Opening', 'Increase', 'Decrease'].contains(movementType)) {
      throw ArgumentError('Invalid stock movement type.');
    }
    return _database.insertStockMovement(
      StockMovementRecord(
        variety: normalizedVariety,
        unit: unit,
        movementType: movementType,
        quantityMilli: milli,
        reason: normalizedReason,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
  }

  Future<List<StockMovementRecord>> listMovements() =>
      _database.getStockMovements();
}
