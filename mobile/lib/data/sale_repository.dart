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


  Future<int> correctTotal({
    required int saleId,
    required String correctedAmount,
    required String reason,
  }) async {
    final paisa = parseScaledNumber(correctedAmount, scale: 2);
    if (paisa == null || paisa <= 0) {
      throw ArgumentError('Corrected sale amount must be positive with at most 2 decimals.');
    }
    return _database.correctTraderRecord(
      recordType: 'sale',
      recordId: saleId,
      correctedValue: paisa,
      reason: reason,
    );
  }

  Future<List<Map<String, Object?>>> correctionHistory(int saleId) =>
      _database.listTraderRecordCorrections(recordType: 'sale', recordId: saleId);

  Future<int> correctQuantity({
    required int saleId,
    required String correctedQuantity,
    required String reason,
  }) async {
    final milli = parseScaledNumber(correctedQuantity, scale: 3);
    if (milli == null || milli <= 0) {
      throw ArgumentError('Corrected quantity must be positive with at most 3 decimals.');
    }
    return _database.correctRecordQuantity(
      recordType: 'sale',
      recordId: saleId,
      correctedQuantityMilli: milli,
      reason: reason,
    );
  }

  Future<List<Map<String, Object?>>> quantityCorrectionHistory(int saleId) =>
      _database.listQuantityCorrections(recordType: 'sale', recordId: saleId);

  Future<void> close() => _database.close();
}
