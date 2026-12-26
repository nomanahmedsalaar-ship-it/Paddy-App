class FarmActivity {
  const FarmActivity({
    this.id,
    required this.seasonId,
    required this.activityType,
    required this.description,
    required this.quantityMilli,
    required this.unit,
    required this.amountPaisa,
    required this.occurredOn,
    required this.createdAt,
  });

  final int? id;
  final int seasonId;
  final String activityType;
  final String description;
  final int? quantityMilli;
  final String unit;
  final int amountPaisa;
  final String occurredOn;
  final String createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'season_id': seasonId,
        'activity_type': activityType,
        'description': description,
        'quantity_milli': quantityMilli,
        'unit': unit,
        'amount_paisa': amountPaisa,
        'occurred_on': occurredOn,
        'created_at': createdAt,
      };

  factory FarmActivity.fromMap(Map<String, Object?> map) => FarmActivity(
        id: map['id'] as int,
        seasonId: map['season_id'] as int,
        activityType: map['activity_type'] as String,
        description: map['description'] as String,
        quantityMilli: map['quantity_milli'] as int?,
        unit: map['unit'] as String,
        amountPaisa: map['amount_paisa'] as int,
        occurredOn: map['occurred_on'] as String,
        createdAt: map['created_at'] as String,
      );
}

class FarmExpenseBreakdownLine {
  const FarmExpenseBreakdownLine({
    required this.activityType,
    required this.amountPaisa,
    required this.entryCount,
  });

  final String activityType;
  final int amountPaisa;
  final int entryCount;
}
