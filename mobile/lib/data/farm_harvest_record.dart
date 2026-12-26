class HarvestRecord {
  const HarvestRecord({
    this.id,
    required this.seasonId,
    required this.quantityMilli,
    required this.unit,
    required this.quality,
    required this.notes,
    required this.harvestedOn,
    required this.createdAt,
  });

  final int? id;
  final int seasonId;
  final int quantityMilli;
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
    required this.quantityMilli,
    required this.unit,
    required this.receivedOn,
    required this.createdAt,
  });

  final int? id;
  final int seasonId;
  final int? harvestId;
  final String buyer;
  final String description;
  final int amountPaisa;
  final int? quantityMilli;
  final String unit;
  final String receivedOn;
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
        'received_on': receivedOn,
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
        quantityMilli: map['quantity_milli'] as int?,
        unit: map['unit'] as String,
        receivedOn: map['received_on'] as String,
        createdAt: map['created_at'] as String,
      );
}

class FarmSeasonFinancialSummary {
  const FarmSeasonFinancialSummary({
    required this.expensePaisa,
    required this.incomePaisa,
  });

  final int expensePaisa;
  final int incomePaisa;

  int get netPaisa => incomePaisa - expensePaisa;
}
