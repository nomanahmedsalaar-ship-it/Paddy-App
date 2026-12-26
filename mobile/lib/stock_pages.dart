import 'package:flutter/material.dart';

import 'data/purchase_repository.dart';
import 'data/sale_repository.dart';
import 'data/stock_movement_repository.dart';
import 'data/stock_movement_record.dart';
import 'data/stock_summary.dart';
import 'stock_movement_entry_page.dart';

class StockPage extends StatefulWidget {
  const StockPage({
    super.key,
    required this.purchaseRepository,
    required this.saleRepository,
    required this.stockMovementRepository,
  });

  final PurchaseRepository purchaseRepository;
  final SaleRepository saleRepository;
  final StockMovementRepository stockMovementRepository;

  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  late Future<_StockPageData> _stockFuture;

  @override
  void initState() {
    super.initState();
    _stockFuture = _load();
  }

  Future<_StockPageData> _load() async {
    final purchases = await widget.purchaseRepository.listPurchases();
    final sales = await widget.saleRepository.listSales();
    final movements = await widget.stockMovementRepository.listMovements();
    return _StockPageData(
      lines: StockSummaryLine.calculate(
        purchases: purchases,
        sales: sales,
        movements: movements,
      ),
      movements: movements,
    );
  }

  Future<void> _openEntry() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => StockMovementEntryPage(
          repository: widget.stockMovementRepository,
        ),
      ),
    );
    if (saved == true && mounted) {
      setState(() => _stockFuture = _load());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Stock summary')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _openEntry,
          icon: const Icon(Icons.add),
          label: const Text('Opening / Adjustment'),
        ),
        body: FutureBuilder<_StockPageData>(
          future: _stockFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(child: Text('Stock hisaab load nahi ho saka.'));
            }
            final data = snapshot.data!;
            final lines = data.lines;
            final movements = data.movements;
            if (lines.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Stock abhi khali hai. Opening stock add karein ya kharid register mein entry karein.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'Baqi stock = Opening + Kharid - Farokht + Adjustments. Maund, Kg aur Bora alag units hain; automatic conversion nahi hoti. Har opening aur adjustment history mein save hota hai.',
                    ),
                  ),
                ),
                ...lines.map((line) {
                  final negative = line.availableMilli < 0;
                  return Card(
                    child: ListTile(
                      title: Text(
                        line.variety,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Opening: ${formatStockQuantity(line.openingMilli)} ${line.unit}\n'
                        'Kharid: ${formatStockQuantity(line.purchasedMilli)} ${line.unit}\n'
                        'Farokht: ${formatStockQuantity(line.soldMilli)} ${line.unit}\n'
                        'Adjustment: ${formatStockQuantity(line.adjustmentMilli)} ${line.unit}',
                      ),
                      isThreeLine: true,
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${formatStockQuantity(line.availableMilli.abs())} ${line.unit}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: negative ? Colors.red : Colors.green,
                            ),
                          ),
                          Text(negative ? 'Kami' : 'Baqi'),
                        ],
                      ),
                    ),
                  );
                }),
                if (movements.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 18, 4, 8),
                    child: Text(
                      'Stock movement history',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  ...movements.map((movement) => Card(
                        child: ListTile(
                          title: Text('${movement.variety} • ${movement.unit}'),
                          subtitle: Text('${movement.movementType} • ${movement.reason}'),
                          trailing: Text(
                            '${movement.movementType == 'Decrease' ? '-' : '+'}${formatStockQuantity(movement.quantityMilli)}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      )),
                ],
              ],
            );
          },
        ),
      );
}

class _StockPageData {
  const _StockPageData({required this.lines, required this.movements});
  final List<StockSummaryLine> lines;
  final List<StockMovementRecord> movements;
}
