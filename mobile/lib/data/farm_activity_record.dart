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
    this.effectiveAmountPaisa,
    this.correctionCount = 0,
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
  final int? effectiveAmountPaisa;
  final int correctionCount;

  int get currentAmountPaisa => effectiveAmountPaisa ?? amountPaisa;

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
        effectiveAmountPaisa: map['effective_amount_paisa'] as int?,
        correctionCount: (map['correction_count'] as int?) ?? 0,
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


class FarmActivityCorrection {
  const FarmActivityCorrection({
    required this.id,
    required this.activityId,
    required this.previousAmountPaisa,
    required this.correctedAmountPaisa,
    required this.deltaPaisa,
    required this.reason,
    required this.createdAt,
  });

  final int id;
  final int activityId;
  final int previousAmountPaisa;
  final int correctedAmountPaisa;
  final int deltaPaisa;
  final String reason;
  final String createdAt;

  factory FarmActivityCorrection.fromMap(Map<String, Object?> map) =>
      FarmActivityCorrection(
        id: map['id'] as int,
        activityId: map['activity_id'] as int,
        previousAmountPaisa: map['previous_amount_paisa'] as int,
        correctedAmountPaisa: map['corrected_amount_paisa'] as int,
        deltaPaisa: map['delta_paisa'] as int,
        reason: map['reason'] as String,
        createdAt: map['created_at'] as String,
      );
}
