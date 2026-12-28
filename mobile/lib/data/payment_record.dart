class PaymentRecord {
  const PaymentRecord({
    this.id,
    required this.partyId,
    required this.partyName,
    required this.direction,
    required this.description,
    required this.amountPaisa,
    this.effectiveAmountPaisa,
    this.correctionCount = 0,
    required this.createdAt,
  });

  final int? id;
  final int partyId;
  final String partyName;
  /// "Received" means the party paid the business; "Paid" means the business paid the party.
  final String direction;
  final String description;
  final int amountPaisa;
  final int? effectiveAmountPaisa;
  final int correctionCount;
  int get currentAmountPaisa => effectiveAmountPaisa ?? amountPaisa;
  final String createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'party_id': partyId,
        'party_name': partyName,
        'direction': direction,
        'description': description,
        'amount_paisa': amountPaisa,
        'created_at': createdAt,
      };

  factory PaymentRecord.fromMap(Map<String, Object?> map) => PaymentRecord(
        id: map['id'] as int,
        partyId: map['party_id'] as int,
        partyName: map['party_name'] as String,
        direction: map['direction'] as String,
        description: map['description'] as String,
        amountPaisa: map['amount_paisa'] as int,
        effectiveAmountPaisa: map['effective_amount_paisa'] as int?,
        correctionCount: (map['correction_count'] as int?) ?? 0,
        createdAt: map['created_at'] as String,
      );
}
