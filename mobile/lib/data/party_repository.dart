import 'local_database.dart';
import 'party_record.dart';

class PartyRepository {
  PartyRepository(this._database);

  final LocalDatabase _database;

  LocalDatabase get database => _database;

  Future<int> addParty({
    required String name,
    String phone = '',
    required String category,
  }) {
    if (name.trim().isEmpty) {
      throw ArgumentError('Party name is required.');
    }
    return _database.insertParty(
      PartyRecord(
        name: name.trim(),
        phone: phone.trim(),
        category: category,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
  }

  Future<List<PartyRecord>> listParties() => _database.getParties();

  Future<int> addLedgerEntry({
    required int partyId,
    required String description,
    required String amount,
    required bool partyOwesUs,
  }) {
    final paisa = _parseMoneyToPaisa(amount);
    if (paisa == null || paisa <= 0) {
      throw ArgumentError('Amount must be greater than zero and have at most 2 decimals.');
    }
    if (description.trim().isEmpty) {
      throw ArgumentError('Description is required.');
    }
    return _database.insertPartyLedgerEntry(
      PartyLedgerEntry(
        partyId: partyId,
        description: description.trim(),
        amountPaisa: paisa,
        balanceDeltaPaisa: partyOwesUs ? paisa : -paisa,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
  }

  Future<List<PartyLedgerEntry>> listEntries(int partyId) =>
      _database.getPartyLedgerEntries(partyId);

  Future<int> getBalancePaisa(int partyId) =>
      _database.getPartyBalancePaisa(partyId);


  Future<int> correctLedgerEntry({
    required int entryId,
    required String correctedAmount,
    required bool partyOwesUs,
    required String reason,
  }) async {
    final paisa = _parseMoneyToPaisa(correctedAmount);
    if (paisa == null) {
      throw ArgumentError('Corrected ledger amount must have at most 2 decimals.');
    }
    return _database.correctTraderRecord(
      recordType: 'ledger',
      recordId: entryId,
      correctedValue: partyOwesUs ? paisa : -paisa,
      reason: reason,
    );
  }

  Future<int> getEffectiveLedgerDeltaPaisa(int entryId) async {
    final db = await _database.database;
    final rows = await db.query(
      'party_ledger_entries',
      columns: ['balance_delta_paisa'],
      where: 'id = ?',
      whereArgs: [entryId],
      limit: 1,
    );
    if (rows.isEmpty) throw ArgumentError('Khata entry nahi mili.');
    final corrections = await db.rawQuery(
      'SELECT COALESCE(SUM(delta), 0) AS total '
      'FROM trader_record_corrections WHERE record_type = ? AND record_id = ?',
      ['ledger', entryId],
    );
    return (rows.first['balance_delta_paisa'] as int) +
        ((corrections.first['total'] as int?) ?? 0);
  }

  Future<List<Map<String, Object?>>> correctionHistory(int entryId) =>
      _database.listTraderRecordCorrections(recordType: 'ledger', recordId: entryId);

  int? _parseMoneyToPaisa(String value) {
    final input = value.trim();
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(input)) return null;
    final parts = input.split('.');
    final rupees = int.tryParse(parts[0]);
    final paisa = int.tryParse(
      (parts.length == 2 ? parts[1] : '').padRight(2, '0'),
    );
    if (rupees == null || paisa == null) return null;
    return rupees * 100 + paisa;
  }
}
