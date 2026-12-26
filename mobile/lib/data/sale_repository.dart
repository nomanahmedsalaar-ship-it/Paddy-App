import 'local_database.dart';
import 'sale_record.dart';
import 'purchase_record.dart';

class SaleRepository {
  SaleRepository(this._database);

  final LocalDatabase _database;

  Future<int> saveSale({
    required int partyId,
    required String buyer,
    required String variety,
    required String quantity,
    required String unit,
    required String rate,
  }) async {
    if (buyer.trim().isEmpty || variety.trim().isEmpty) {
      throw ArgumentError('Buyer and variety are required.');
    }
    final totalPaisa = calculatePurchaseTotalPaisa(quantity, rate);
    if (totalPaisa == null || totalPaisa <= 0) {
      throw ArgumentError('Sale quantity and rate must produce a positive total.');
    }
    return _database.insertSaleWithReceivable(
      SaleRecord(
        buyer: buyer.trim(),
        partyId: partyId,
        variety: variety.trim(),
        quantity: quantity.trim(),
        unit: unit,
        rate: rate.trim(),
        totalPaisa: totalPaisa,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
  }

  Future<List<SaleRecord>> listSales() => _database.getSales();

  Future<void> close() => _database.close();
}
