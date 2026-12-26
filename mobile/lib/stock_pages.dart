import 'package:flutter/material.dart';

import 'data/purchase_record.dart';
import 'data/purchase_repository.dart';
import 'data/sale_record.dart';
import 'data/sale_repository.dart';
import 'data/stock_summary.dart';

class StockPage extends StatelessWidget {
  const StockPage({
    super.key,
    required this.purchaseRepository,
    required this.saleRepository,
  });

  final PurchaseRepository purchaseRepository;
  final SaleRepository saleRepository;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Stock summary')),
        body: FutureBuilder<List<StockSummaryLine>>(
          future: _load(),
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
                    'Stock abhi khali hai. Kharid register mein entry karne ke baad yahan hisaab nazar aayega.',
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
                      'Yeh andazati quantity hai: kharid minus farokht. Har unit alag rakhi gayi hai; Maund, Kg aur Bora ki automatic conversion abhi nahi hoti. Opening stock aur stock adjustment abhi shamil nahi.',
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
                        'Kharid: ${formatStockQuantity(line.purchasedMilli)} ${line.unit}\n'
                        'Farokht: ${formatStockQuantity(line.soldMilli)} ${line.unit}',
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

  Future<List<StockSummaryLine>> _load() async {
    final purchases = await purchaseRepository.listPurchases();
    final sales = await saleRepository.listSales();
    return StockSummaryLine.calculate(
      purchases: purchases,
      sales: sales,
    );
  }
}
