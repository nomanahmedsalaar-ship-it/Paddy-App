class PartyRecord {
  const PartyRecord({
    this.id,
    required this.name,
    required this.phone,
    required this.category,
    required this.createdAt,
  });

  final int? id;
  final String name;
  final String phone;
  final String category;
  final String createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'category': category,
        'created_at': createdAt,
      };

  factory PartyRecord.fromMap(Map<String, Object?> map) => PartyRecord(
        id: map['id'] as int,
        name: map['name'] as String,
        phone: map['phone'] as String,
        category: map['category'] as String,
        createdAt: map['created_at'] as String,
      );
}

class PartyLedgerEntry {
  const PartyLedgerEntry({
    this.id,
    required this.partyId,
    required this.description,
    required this.amountPaisa,
    required this.balanceDeltaPaisa,
    this.sourceType = 'manual',
    this.sourceId,
    required this.createdAt,
  });

  final int? id;
  final int partyId;
  final String description;
  final int amountPaisa;
  /// Positive means the party owes the business; negative means we owe them.
  final int balanceDeltaPaisa;
  final String createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'party_id': partyId,
        'description': description,
        'amount_paisa': amountPaisa,
        'balance_delta_paisa': balanceDeltaPaisa,
        'created_at': createdAt,
      };

  factory PartyLedgerEntry.fromMap(Map<String, Object?> map) =>
      PartyLedgerEntry(
        id: map['id'] as int,
        partyId: map['party_id'] as int,
        description: map['description'] as String,
        amountPaisa: map['amount_paisa'] as int,
        balanceDeltaPaisa: map['balance_delta_paisa'] as int,
        sourceType: (map['source_type'] as String?) ?? 'manual',
        sourceId: map['source_id'] as int?,
        createdAt: map['created_at'] as String,
      );
}
