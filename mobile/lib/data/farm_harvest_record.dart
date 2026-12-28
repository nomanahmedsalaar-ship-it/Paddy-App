class HarvestRecord {
  const HarvestRecord({
    this.id,
    required this.seasonId,
    required this.quantityMilli,
    this.effectiveQuantityMilli,
    this.correctionCount = 0,
    required this.unit,
    required this.quality,
    required this.notes,
    required this.harvestedOn,
    required this.createdAt,
  });

  final int? id;
  final int seasonId;
  final int quantityMilli;
  final int? effectiveQuantityMilli;
  final int correctionCount;
  final String unit;
  final String quality;
  final String notes;
  final String harvestedOn;
  final String createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'season_id': seasonId,
        'quantity_milli': quantityMilli,
        'unit': unit,
        'quality': quality,
        'notes': notes,
        'harvested_on': harvestedOn,
        'created_at': createdAt,
      };

  factory HarvestRecord.fromMap(Map<String, Object?> map) => HarvestRecord(
        id: map['id'] as int,
        seasonId: map['season_id'] as int,
        quantityMilli: map['quantity_milli'] as int,
        effectiveQuantityMilli: map['effective_quantity_milli'] as int?,
        correctionCount: (map['correction_count'] as int?) ?? 0,
        unit: map['unit'] as String,
        quality: map['quality'] as String,
        notes: map['notes'] as String,
        harvestedOn: map['harvested_on'] as String,
        createdAt: map['created_at'] as String,
      );
}

class FarmIncomeRecord {
  const FarmIncomeRecord({
    this.id,
    required this.seasonId,
    required this.harvestId,
    required this.buyer,
    required this.description,
    required this.amountPaisa,
    this.effectiveAmountPaisa,
    this.correctionCount = 0,
    required this.quantityMilli,
    required this.unit,
    required this.saleOn,
    required this.createdAt,
  });

  final int? id;
  final int seasonId;
  final int? harvestId;
  final String buyer;
  final String description;
  final int amountPaisa;
  final int? effectiveAmountPaisa;
  final int correctionCount;
  final int? quantityMilli;
  final String unit;
  final String saleOn;
  final String createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'season_id': seasonId,
        'harvest_id': harvestId,
        'buyer': buyer,
        'description': description,
        'amount_paisa': amountPaisa,
        'quantity_milli': quantityMilli,
        'unit': unit,
        'sale_on': saleOn,
        'created_at': createdAt,
      };

  factory FarmIncomeRecord.fromMap(Map<String, Object?> map) =>
      FarmIncomeRecord(
        id: map['id'] as int,
        seasonId: map['season_id'] as int,
        harvestId: map['harvest_id'] as int?,
        buyer: map['buyer'] as String,
        description: map['description'] as String,
        amountPaisa: map['amount_paisa'] as int,
        effectiveAmountPaisa: map['effective_amount_paisa'] as int?,
        correctionCount: (map['correction_count'] as int?) ?? 0,
        quantityMilli: map['quantity_milli'] as int?,
        unit: map['unit'] as String,
        saleOn: map['sale_on'] as String,
        createdAt: map['created_at'] as String,
      );
}

class FarmSeasonFinancialSummary {
  const FarmSeasonFinancialSummary({
    required this.expensePaisa,
    required this.incomePaisa,
    required this.areaMilli,
    required this.areaUnit,
  });

  final int expensePaisa;
  final int incomePaisa;
  final int areaMilli;
  final String areaUnit;

  int get netPaisa => incomePaisa - expensePaisa;

  int get expensePerAreaPaisa =>
      ((expensePaisa * 2000) + areaMilli) ~/ (areaMilli * 2);

  int get incomePerAreaPaisa =>
      ((incomePaisa * 2000) + areaMilli) ~/ (areaMilli * 2);

  int get netPerAreaPaisa => incomePerAreaPaisa - expensePerAreaPaisa;
}


class FarmSeasonYieldLine {
  const FarmSeasonYieldLine({
    required this.unit,
    required this.totalQuantityMilli,
    required this.yieldPerAreaMilli,
  });

  final String unit;
  final int totalQuantityMilli;
  final int yieldPerAreaMilli;
}

class FarmSeasonYieldSummary {
  const FarmSeasonYieldSummary({
    required this.areaMilli,
    required this.areaUnit,
    required this.lines,
  });

  final int areaMilli;
  final String areaUnit;
  final List<FarmSeasonYieldLine> lines;
}


class FarmRecordCorrection {
  const FarmRecordCorrection({
    required this.id,
    required this.recordType,
    required this.recordId,
    required this.previousValue,
    required this.correctedValue,
    required this.delta,
    required this.reason,
    required this.createdAt,
  });

  final int id;
  final String recordType;
  final int recordId;
  final int previousValue;
  final int correctedValue;
  final int delta;
  final String reason;
  final String createdAt;

  factory FarmRecordCorrection.fromMap(Map<String, Object?> map) =>
      FarmRecordCorrection(
        id: map['id'] as int,
        recordType: map['record_type'] as String,
        recordId: map['record_id'] as int,
        previousValue: map['previous_value'] as int,
        correctedValue: map['corrected_value'] as int,
        delta: map['delta'] as int,
        reason: map['reason'] as String,
        createdAt: map['created_at'] as String,
      );
}
