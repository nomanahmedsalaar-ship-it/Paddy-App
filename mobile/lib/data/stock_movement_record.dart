class StockMovementRecord {
  const StockMovementRecord({
    this.id,
    required this.variety,
    required this.unit,
    required this.movementType,
    required this.quantityMilli,
    required this.reason,
    required this.createdAt,
  });

  final int? id;
  final String variety;
  final String unit;
  final String movementType;
  final int quantityMilli;
  final String reason;
  final String createdAt;

  factory StockMovementRecord.fromMap(Map<String, Object?> map) =>
      StockMovementRecord(
        id: map['id'] as int?,
        variety: map['variety'] as String,
        unit: map['unit'] as String,
        movementType: map['movement_type'] as String,
        quantityMilli: map['quantity_milli'] as int,
        reason: map['reason'] as String,
        createdAt: map['created_at'] as String,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'variety': variety,
        'unit': unit,
        'movement_type': movementType,
        'quantity_milli': quantityMilli,
        'reason': reason,
        'created_at': createdAt,
      };

  int get signedQuantityMilli =>
      movementType == 'Decrease' ? -quantityMilli : quantityMilli;
}
