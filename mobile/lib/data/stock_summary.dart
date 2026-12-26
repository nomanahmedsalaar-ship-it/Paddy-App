import 'purchase_record.dart';
import 'sale_record.dart';

class StockSummaryLine {
  const StockSummaryLine({
    required this.variety,
    required this.unit,
    required this.purchasedMilli,
    required this.soldMilli,
  });

  final String variety;
  final String unit;
  final int purchasedMilli;
  final int soldMilli;

  int get availableMilli => purchasedMilli - soldMilli;

  static List<StockSummaryLine> calculate({
    required List<PurchaseRecord> purchases,
    required List<SaleRecord> sales,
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

    final result = totals.values
        .map((line) => StockSummaryLine(
              variety: line.variety,
              unit: line.unit,
              purchasedMilli: line.purchasedMilli,
              soldMilli: line.soldMilli,
            ))
        .toList(growable: false);
    result.sort((a, b) {
      final varietyOrder = a.variety.toLowerCase().compareTo(b.variety.toLowerCase());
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
}

String formatStockQuantity(int milli) {
  final whole = milli ~/ 1000;
  final fraction = (milli % 1000).toString().padLeft(3, '0');
  final trimmed = fraction.replaceFirst(RegExp(r'0+$'), '');
  return trimmed.isEmpty ? '$whole' : '$whole.$trimmed';
}
