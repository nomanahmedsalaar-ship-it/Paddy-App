class SaleRecord {
  const SaleRecord({
    this.id,
    required this.buyer,
    required this.partyId,
    required this.variety,
    required this.quantity,
    required this.unit,
    required this.rate,
    required this.totalPaisa,
    this.effectiveTotalPaisa,
    this.correctionCount = 0,
    required this.createdAt,
  });

  final int? id;
  final String buyer;
  final int partyId;
  final String variety;
  final String quantity;
  final String unit;
  final String rate;
  final int totalPaisa;
  final int? effectiveTotalPaisa;
  final int correctionCount;
  int get currentTotalPaisa => effectiveTotalPaisa ?? totalPaisa;
  final String createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'buyer': buyer,
        'party_id': partyId,
        'variety': variety,
        'quantity': quantity,
        'unit': unit,
        'rate': rate,
        'total_paisa': totalPaisa,
        'created_at': createdAt,
      };

  factory SaleRecord.fromMap(Map<String, Object?> map) => SaleRecord(
        id: map['id'] as int,
        buyer: map['buyer'] as String,
        partyId: map['party_id'] as int,
        variety: map['variety'] as String,
        quantity: map['quantity'] as String,
        unit: map['unit'] as String,
        rate: map['rate'] as String,
        totalPaisa: map['total_paisa'] as int,
        effectiveTotalPaisa: map['effective_total_paisa'] as int?,
        correctionCount: (map['correction_count'] as int?) ?? 0,
        createdAt: map['created_at'] as String,
      );
}
