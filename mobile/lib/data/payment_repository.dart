import 'local_database.dart';
import 'payment_record.dart';

class PaymentRepository {
  PaymentRepository(this._database);

  final LocalDatabase _database;

  Future<int> savePayment({
    required int partyId,
    required String partyName,
    required String direction,
    required String amount,
    required String description,
  }) {
    final paisa = _parseMoneyToPaisa(amount);
    if (partyName.trim().isEmpty || description.trim().isEmpty) {
      throw ArgumentError('Party and description are required.');
    }
    if (direction != 'Received' && direction != 'Paid') {
      throw ArgumentError('Select Received or Paid.');
    }
    if (paisa == null || paisa <= 0) {
      throw ArgumentError('Amount must be positive with at most 2 decimals.');
    }
    return _database.insertPaymentWithLedgerEntry(
      PaymentRecord(
        partyId: partyId,
        partyName: partyName.trim(),
        direction: direction,
        description: description.trim(),
        amountPaisa: paisa,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
  }

  Future<List<PaymentRecord>> listPayments() => _database.getPayments();


  Future<int> correctAmount({
    required int paymentId,
    required String correctedAmount,
    required String reason,
  }) async {
    final paisa = _parseMoneyToPaisa(correctedAmount);
    if (paisa == null || paisa <= 0) {
      throw ArgumentError('Corrected payment amount must be positive with at most 2 decimals.');
    }
    return _database.correctTraderRecord(
      recordType: 'payment',
      recordId: paymentId,
      correctedValue: paisa,
      reason: reason,
    );
  }

  Future<List<Map<String, Object?>>> correctionHistory(int paymentId) =>
      _database.listTraderRecordCorrections(recordType: 'payment', recordId: paymentId);

  int? _parseMoneyToPaisa(String value) {
    final input = value.trim();
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(input)) return null;
    final parts = input.split('.');
    final rupees = int.tryParse(parts[0]);
    final paisa = int.tryParse((parts.length == 2 ? parts[1] : '').padRight(2, '0'));
    if (rupees == null || paisa == null) return null;
    return rupees * 100 + paisa;
  }
}
