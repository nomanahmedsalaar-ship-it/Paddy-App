import 'local_database.dart';
import 'purchase_record.dart';

class PurchaseRepository {
  PurchaseRepository(this._database);

  final LocalDatabase _database;

  Future<int> savePurchase({
    required String supplier,
    required String variety,
    required String quantity,
    required String unit,
    required String rate,
  }) async {
    final totalPaisa = calculatePurchaseTotalPaisa(quantity, rate);
    if (totalPaisa == null) {
      throw ArgumentError('Purchase quantity or rate is invalid.');
    }
    return _database.insertPurchase(
      PurchaseRecord(
        supplier: supplier.trim(),
        variety: variety.trim(),
        quantity: quantity.trim(),
        unit: unit,
        rate: rate.trim(),
        totalPaisa: totalPaisa,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
  }

  Future<List<PurchaseRecord>> listPurchases() => _database.getPurchases();

  Future<int> correctTotal({
    required int purchaseId,
    required String correctedAmount,
    required String reason,
  }) async {
    final paisa = parseScaledNumber(correctedAmount, scale: 2);
    if (paisa == null || paisa <= 0) {
      throw ArgumentError(
        'Corrected purchase amount must be positive with at most 2 decimals.',
      );
    }
    return _database.correctPurchaseTotal(
      purchaseId: purchaseId,
      correctedValue: paisa,
      reason: reason,
    );
  }

  Future<List<Map<String, Object?>>> correctionHistory(int purchaseId) =>
      _database.listPurchaseCorrections(purchaseId);

  Future<int> correctQuantity({
    required int purchaseId,
    required String correctedQuantity,
    required String reason,
  }) async {
    final milli = parseScaledNumber(correctedQuantity, scale: 3);
    if (milli == null || milli <= 0) {
      throw ArgumentError('Corrected quantity must be positive with at most 3 decimals.');
    }
    return _database.correctRecordQuantity(
      recordType: 'purchase',
      recordId: purchaseId,
      correctedQuantityMilli: milli,
      reason: reason,
    );
  }

  Future<List<Map<String, Object?>>> quantityCorrectionHistory(int purchaseId) =>
      _database.listQuantityCorrections(recordType: 'purchase', recordId: purchaseId);

  Future<void> close() => _database.close();
}
