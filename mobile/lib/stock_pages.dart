import 'package:flutter/material.dart';

import 'data/purchase_repository.dart';
import 'data/sale_repository.dart';
import 'data/stock_movement_repository.dart';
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
  late Future<List<StockSummaryLine>> _stockFuture;

  @override
  void initState() {
    super.initState();
    _stockFuture = _load();
  }

  Future<List<StockSummaryLine>> _load() async {
    final purchases = await widget.purchaseRepository.listPurchases();
    final sales = await widget.saleRepository.listSales();
    final movements = await widget.stockMovementRepository.listMovements();
    return StockSummaryLine.calculate(
      purchases: purchases,
      sales: sales,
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
        body: FutureBuilder<List<StockSummaryLine>>(
          future: _stockFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(child: Text('Stock hisaab load nahi ho saka.'));
            }
            final lines = snapshot.data ?? [];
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
              ],
            );
          },
        ),
      );
}
