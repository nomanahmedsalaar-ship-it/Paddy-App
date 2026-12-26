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

  Future<void> close() => _database.close();
}
