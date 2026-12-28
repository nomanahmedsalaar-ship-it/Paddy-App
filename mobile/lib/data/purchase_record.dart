class PurchaseRecord {
  const PurchaseRecord({
    this.id,
    required this.supplier,
    required this.variety,
    required this.quantity,
    required this.unit,
    required this.rate,
    required this.totalPaisa,
    this.effectiveTotalPaisa,
    this.correctionCount = 0,
    this.effectiveQuantityMilli,
    this.quantityCorrectionCount = 0,
    required this.createdAt,
  });

  final int? id;
  final String supplier;
  final String variety;
  final String quantity;
  final String unit;
  final String rate;
  final int totalPaisa;
  final int? effectiveTotalPaisa;
  final int correctionCount;
  final int? effectiveQuantityMilli;
  final int quantityCorrectionCount;
  int get currentTotalPaisa => effectiveTotalPaisa ?? totalPaisa;
  int get currentQuantityMilli =>
      effectiveQuantityMilli ?? (parseScaledNumber(quantity, scale: 3) ?? 0);
  final String createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'supplier': supplier,
        'variety': variety,
        'quantity': quantity,
        'unit': unit,
        'rate': rate,
        'total_paisa': totalPaisa,
        'created_at': createdAt,
      };

  factory PurchaseRecord.fromMap(Map<String, Object?> map) => PurchaseRecord(
        id: map['id'] as int,
        supplier: map['supplier'] as String,
        variety: map['variety'] as String,
        quantity: map['quantity'] as String,
        unit: map['unit'] as String,
        rate: map['rate'] as String,
        totalPaisa: map['total_paisa'] as int,
        effectiveTotalPaisa: map['effective_total_paisa'] as int?,
        correctionCount: (map['correction_count'] as int?) ?? 0,
        effectiveQuantityMilli: map['effective_quantity_milli'] as int?,
        quantityCorrectionCount: (map['quantity_correction_count'] as int?) ?? 0,
        createdAt: map['created_at'] as String,
      );
}

/// Converts a non-negative decimal string to an integer at [scale] precision.
/// Rejects excess precision rather than silently changing a user's figures.
int? parseScaledNumber(String value, {required int scale}) {
  final input = value.trim();
  if (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(input)) return null;
  final parts = input.split('.');
  final fraction = parts.length == 2 ? parts[1] : '';
  if (fraction.length > scale) return null;
  final digits = parts[0] + fraction.padRight(scale, '0');
  return int.tryParse(digits);
}

/// Quantity is stored to 3 decimal places and rate to 2 (paisa).
/// The returned amount is integer paisa, rounded half-up.
int? calculatePurchaseTotalPaisa(String quantity, String rate) {
  final quantityMilli = parseScaledNumber(quantity, scale: 3);
  final ratePaisa = parseScaledNumber(rate, scale: 2);
  if (quantityMilli == null ||
      ratePaisa == null ||
      quantityMilli <= 0 ||
      ratePaisa < 0) {
    return null;
  }
  final product = quantityMilli * ratePaisa;
  return (product + 500) ~/ 1000;
}

String formatPaisa(int paisa) {
  final rupees = paisa ~/ 100;
  final cents = (paisa % 100).toString().padLeft(2, '0');
  final grouped = rupees.toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (match) => ',',
      );
  return '$grouped.$cents';
}
