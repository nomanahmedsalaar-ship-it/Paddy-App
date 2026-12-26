import 'purchase_record.dart';
import 'sale_record.dart';
import 'stock_movement_record.dart';

class StockSummaryLine {
  const StockSummaryLine({
    required this.variety,
    required this.unit,
    required this.purchasedMilli,
    required this.soldMilli,
    this.openingMilli = 0,
    this.adjustmentMilli = 0,
  });

  final String variety;
  final String unit;
  final int purchasedMilli;
  final int soldMilli;
  final int openingMilli;
  final int adjustmentMilli;

  int get availableMilli =>
      openingMilli + purchasedMilli - soldMilli + adjustmentMilli;

  static List<StockSummaryLine> calculate({
    required List<PurchaseRecord> purchases,
    required List<SaleRecord> sales,
    List<StockMovementRecord> movements = const [],
  }) {
    final totals = <String, _MutableStockLine>{};

    for (final purchase in purchases) {
      final quantity = parseScaledNumber(purchase.quantity, scale: 3);
      if (quantity == null || quantity <= 0) continue;
      final key = _key(purchase.variety, purchase.unit);
      final line = totals.putIfAbsent(
        key,
        () => _MutableStockLine(purchase.variety, purchase.unit),
      );
      line.purchasedMilli += quantity;
    }

    for (final sale in sales) {
      final quantity = parseScaledNumber(sale.quantity, scale: 3);
      if (quantity == null || quantity <= 0) continue;
      final key = _key(sale.variety, sale.unit);
      final line = totals.putIfAbsent(
        key,
        () => _MutableStockLine(sale.variety, sale.unit),
      );
      line.soldMilli += quantity;
    }

    for (final movement in movements) {
      final key = _key(movement.variety, movement.unit);
      final line = totals.putIfAbsent(
        key,
        () => _MutableStockLine(movement.variety, movement.unit),
      );
      if (movement.movementType == 'Opening') {
        line.openingMilli += movement.quantityMilli;
      } else {
        line.adjustmentMilli += movement.signedQuantityMilli;
      }
    }

    final result = totals.values
        .map((line) => StockSummaryLine(
              variety: line.variety,
              unit: line.unit,
              purchasedMilli: line.purchasedMilli,
              soldMilli: line.soldMilli,
              openingMilli: line.openingMilli,
              adjustmentMilli: line.adjustmentMilli,
            ))
        .toList(growable: false);
    result.sort((a, b) {
      final varietyOrder =
          a.variety.toLowerCase().compareTo(b.variety.toLowerCase());
      return varietyOrder != 0 ? varietyOrder : a.unit.compareTo(b.unit);
    });
    return result;
  }

  static String _key(String variety, String unit) =>
      '${variety.trim().toLowerCase()}|$unit';
}

class _MutableStockLine {
  _MutableStockLine(this.variety, this.unit);

  final String variety;
  final String unit;
  int purchasedMilli = 0;
  int soldMilli = 0;
  int openingMilli = 0;
  int adjustmentMilli = 0;
}

String formatStockQuantity(int milli) {
  final negative = milli < 0;
  final absolute = milli.abs();
  final whole = absolute ~/ 1000;
  final fraction = (absolute % 1000).toString().padLeft(3, '0');
  final trimmed = fraction.replaceFirst(RegExp(r'0+$'), '');
  final value = trimmed.isEmpty ? '$whole' : '$whole.$trimmed';
  return negative ? '-$value' : value;
}
