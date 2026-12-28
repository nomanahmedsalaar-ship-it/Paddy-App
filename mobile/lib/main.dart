import 'package:flutter/material.dart';

import 'data/local_database.dart';
import 'data/purchase_record.dart';
import 'data/purchase_repository.dart';
import 'data/party_repository.dart';
import 'data/sale_repository.dart';
import 'data/payment_repository.dart';
import 'data/stock_movement_repository.dart';
import 'data/farmer_repository.dart';
import 'party_pages.dart';
import 'sale_pages.dart';
import 'payment_pages.dart';
import 'stock_pages.dart';
import 'farmer_pages.dart';

void main() => runApp(PaddyApp());

class PaddyApp extends StatelessWidget {
  factory PaddyApp({
    Key? key,
    PurchaseRepository? purchaseRepository,
    PartyRepository? partyRepository,
    SaleRepository? saleRepository,
    PaymentRepository? paymentRepository,
    StockMovementRepository? stockMovementRepository,
    FarmerRepository? farmerRepository,
  }) {
    final database = LocalDatabase();
    final parties = partyRepository ?? PartyRepository(database);
    return PaddyApp._(
      key: key,
      purchaseRepository: purchaseRepository ?? PurchaseRepository(parties.database),
      partyRepository: parties,
      saleRepository: saleRepository ?? SaleRepository(parties.database),
      paymentRepository: paymentRepository ?? PaymentRepository(parties.database),
      stockMovementRepository: stockMovementRepository ?? StockMovementRepository(parties.database),
      farmerRepository: farmerRepository ?? FarmerRepository(parties.database),
    );
  }

  const PaddyApp._({
    super.key,
    required this.purchaseRepository,
    required this.partyRepository,
    required this.saleRepository,
    required this.paymentRepository,
    required this.stockMovementRepository,
    required this.farmerRepository,
  });

  final PurchaseRepository purchaseRepository;
  final PartyRepository partyRepository;
  final SaleRepository saleRepository;
  final PaymentRepository paymentRepository;
  final StockMovementRepository stockMovementRepository;
  final FarmerRepository farmerRepository;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Paddy App — Digital Munshi',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF246B45)),
          useMaterial3: true,
          scaffoldBackgroundColor: const Color(0xFFF7F8F5),
        ),
        home: WorkspacePage(
          purchaseRepository: purchaseRepository,
          partyRepository: partyRepository,
          saleRepository: saleRepository,
          paymentRepository: paymentRepository,
          stockMovementRepository: stockMovementRepository,
          farmerRepository: farmerRepository,
        ),
      );
}

class WorkspacePage extends StatelessWidget {
  const WorkspacePage({
    super.key,
    required this.purchaseRepository,
    required this.partyRepository,
    required this.saleRepository,
    required this.paymentRepository,
    required this.stockMovementRepository,
    required this.farmerRepository,
  });

  final PurchaseRepository purchaseRepository;
  final PartyRepository partyRepository;
  final SaleRepository saleRepository;
  final PaymentRepository paymentRepository;
  final StockMovementRepository stockMovementRepository;
  final FarmerRepository farmerRepository;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Paddy App'), centerTitle: false),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                const Text('Digital Munshi',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Apna kaam asaan alfaaz mein record karein.',
                    style: TextStyle(fontSize: 18)),
                const SizedBox(height: 28),
                _WorkspaceCard(
                  title: 'Tijarat / Trader',
                  subtitle: 'Kharid, farokht, stock aur hisaab',
                  icon: Icons.storefront,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MunshiHome(
                        workspace: 'Trader',
                        purchaseRepository: purchaseRepository,
                        partyRepository: partyRepository,
                        saleRepository: saleRepository,
                        paymentRepository: paymentRepository,
                        stockMovementRepository: stockMovementRepository,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _WorkspaceCard(
                  title: 'Zaraat / Farmer',
                  subtitle: 'Zameen, fasal, pani aur kharcha',
                  icon: Icons.agriculture,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FarmerWorkspacePage(repository: farmerRepository),
                    ),
                  ),
                ),
                const Spacer(),
                const Text(
                  'Login, cloud sync aur backup abhi tayyar nahi.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
}

class _WorkspaceCard extends StatelessWidget {
  const _WorkspaceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                Icon(icon,
                    size: 42, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 21, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 5),
                      Text(subtitle, style: const TextStyle(fontSize: 15)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      );
}

class MunshiHome extends StatelessWidget {
  const MunshiHome({
    super.key,
    required this.workspace,
    required this.purchaseRepository,
    required this.partyRepository,
    required this.saleRepository,
    required this.paymentRepository,
    required this.stockMovementRepository,
  });

  final String workspace;
  final PurchaseRepository purchaseRepository;
  final PartyRepository partyRepository;
  final SaleRepository saleRepository;
  final PaymentRepository paymentRepository;
  final StockMovementRepository stockMovementRepository;

  @override
  Widget build(BuildContext context) {
    final actions = workspace == 'Trader'
        ? [
            'Nayi kharid',
            'Kharid register',
            'Nayi farokht',
            'Farokht register',
            'Payment / Receipt',
            'Payment register',
            'Stock dekhein',
            'Khata',
          ]
        : ['Naya khet', 'Fasal diary', 'Pani / Aabpashi', 'Kharcha', 'Paidawar'];

    return Scaffold(
      appBar: AppBar(title: Text('$workspace — Digital Munshi')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Aaj aap kya karna chahte hain?',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 18),
            Expanded(
              child: ListView.separated(
                itemCount: actions.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) => SizedBox(
                  height: 68,
                  child: OutlinedButton(
                    onPressed: workspace == 'Trader' && index == 0
                        ? () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PurchaseEntryPage(
                                    repository: purchaseRepository),
                              ),
                            )
                        : workspace == 'Trader' && index == 1
                            ? () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => PurchaseRegisterPage(
                                        repository: purchaseRepository),
                                  ),
                                )
                            : workspace == 'Trader' && index == 2
                                ? () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => SaleEntryPage(
                                          repository: saleRepository,
                                          partyRepository: partyRepository,
                                        ),
                                      ),
                                    )
                                : workspace == 'Trader' && index == 3
                                    ? () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => SaleRegisterPage(
                                                repository: saleRepository),
                                          ),
                                        )
                                    : workspace == 'Trader' && index == 4
                                        ? () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => PaymentEntryPage(
                                                  repository: paymentRepository,
                                                  partyRepository: partyRepository,
                                                ),
                                              ),
                                            )
                                        : workspace == 'Trader' && index == 5
                                            ? () => Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) => PaymentRegisterPage(
                                                        repository: paymentRepository),
                                                  ),
                                                )
                                            : workspace == 'Trader' && index == 6
                                                ? () => Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (_) => StockPage(
                                                          purchaseRepository: purchaseRepository,
                                                          saleRepository: saleRepository,
                                          stockMovementRepository: stockMovementRepository,
                                                        ),
                                                      ),
                                                    )
                                                : workspace == 'Trader' && index == 7
                                                    ? () => Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (_) => PartyRegisterPage(
                                                            repository: partyRepository),
                                                      ),
                                                    )
                                                : () => ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                      const SnackBar(
                                                        content: Text(
                                                            'Yeh feature abhi tayyar ho raha hai.'),
                                                      ),
                                                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(actions[index],
                          style: const TextStyle(fontSize: 18)),
                    ),
                  ),
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Voice Munshi aglay development phase mein.'),
                ),
              ),
              icon: const Icon(Icons.mic),
              label: const Padding(
                padding: EdgeInsets.all(14),
                child: Text('Munshi se baat karein',
                    style: TextStyle(fontSize: 18)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PurchaseRegisterPage extends StatefulWidget {
  const PurchaseRegisterPage({super.key, required this.repository});

  final PurchaseRepository repository;

  @override
  State<PurchaseRegisterPage> createState() => _PurchaseRegisterPageState();
}

class _PurchaseRegisterPageState extends State<PurchaseRegisterPage> {
  late Future<List<PurchaseRecord>> _records;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _records = widget.repository.listPurchases();

  Future<void> _correct(PurchaseRecord record) async {
    final amount = TextEditingController(
      text: formatPaisa(record.currentTotalPaisa),
    );
    final reason = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kharid amount correction'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Correct total (PKR)'),
            ),
            TextField(
              controller: reason,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Correction reason (required)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Save correction'),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await widget.repository.correctTotal(
          purchaseId: record.id!,
          correctedAmount: amount.text,
          reason: reason.text,
        );
        if (mounted) setState(_reload);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Correction save nahi hui: $error')),
          );
        }
      }
    }
    amount.dispose();
    reason.dispose();
  }

  Future<void> _correctQuantity(PurchaseRecord record) async {
    final quantity = TextEditingController(
      text: (record.currentQuantityMilli / 1000).toStringAsFixed(3).replaceFirst(RegExp(r'0+
    final history = await widget.repository.correctionHistory(record.id!);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kharid correction history'),
        content: SizedBox(
          width: double.maxFinite,
          child: history.isEmpty
              ? const Text('Is kharid ki koi correction nahi hui.')
              : ListView(
                  shrinkWrap: true,
                  children: history.map((item) {
                    final previous = item['previous_value'] as int;
                    final corrected = item['corrected_value'] as int;
                    final reason = item['reason'] as String;
                    final createdAt = item['created_at'] as String;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'PKR ${formatPaisa(previous)} → PKR ${formatPaisa(corrected)}',
                      ),
                      subtitle: Text('$reason\n$createdAt'),
                    );
                  }).toList(),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kharid register')),
      body: FutureBuilder<List<PurchaseRecord>>(
        future: _records,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Register load nahi ho saka.'));
          }
          final records = snapshot.data ?? [];
          if (records.isEmpty) {
            return const Center(
              child: Text('Abhi koi kharid record mojood nahi.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: records.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final record = records[index];
              final correctionLabel = record.correctionCount + record.quantityCorrectionCount == 0
                  ? ''
                  : '\n${record.correctionCount} amount, ${record.quantityCorrectionCount} quantity correction(s)';
              return Card(
                child: ListTile(
                  title: Text(
                    record.supplier,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${record.variety} • ${(record.currentQuantityMilli / 1000).toStringAsFixed(3)} ${record.unit} × PKR ${record.rate}'
                    '$correctionLabel',
                  ),
                  isThreeLine: record.correctionCount + record.quantityCorrectionCount > 0,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'PKR ${formatPaisa(record.currentTotalPaisa)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'correct') _correct(record);
                          if (value == 'history') _history(record);
                          if (value == 'quantity') _correctQuantity(record);
                          if (value == 'quantity_history') _quantityHistory(record);
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'correct',
                            child: Text('Correct purchase amount'),
                          ),
                          PopupMenuItem(
                            value: 'history',
                            child: Text('Amount correction history'),
                          ),
                          PopupMenuItem(
                            value: 'quantity',
                            child: Text('Correct quantity'),
                          ),
                          PopupMenuItem(
                            value: 'quantity_history',
                            child: Text('Quantity correction history'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

), '').replaceFirst(RegExp(r'\.
    final history = await widget.repository.correctionHistory(record.id!);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kharid correction history'),
        content: SizedBox(
          width: double.maxFinite,
          child: history.isEmpty
              ? const Text('Is kharid ki koi correction nahi hui.')
              : ListView(
                  shrinkWrap: true,
                  children: history.map((item) {
                    final previous = item['previous_value'] as int;
                    final corrected = item['corrected_value'] as int;
                    final reason = item['reason'] as String;
                    final createdAt = item['created_at'] as String;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'PKR ${formatPaisa(previous)} → PKR ${formatPaisa(corrected)}',
                      ),
                      subtitle: Text('$reason\n$createdAt'),
                    );
                  }).toList(),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kharid register')),
      body: FutureBuilder<List<PurchaseRecord>>(
        future: _records,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Register load nahi ho saka.'));
          }
          final records = snapshot.data ?? [];
          if (records.isEmpty) {
            return const Center(
              child: Text('Abhi koi kharid record mojood nahi.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: records.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final record = records[index];
              final correctionLabel = record.correctionCount == 0
                  ? ''
                  : '\n${record.correctionCount} correction(s)';
              return Card(
                child: ListTile(
                  title: Text(
                    record.supplier,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${record.variety} • ${record.quantity} ${record.unit} × PKR ${record.rate}'
                    '$correctionLabel',
                  ),
                  isThreeLine: record.correctionCount > 0,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'PKR ${formatPaisa(record.currentTotalPaisa)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'correct') _correct(record);
                          if (value == 'history') _history(record);
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'correct',
                            child: Text('Correct purchase amount'),
                          ),
                          PopupMenuItem(
                            value: 'history',
                            child: Text('Correction history'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

), ''),
    );
    final reason = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kharid quantity correction'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: quantity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Correct quantity (${record.unit})'),
          ),
          TextField(
            controller: reason,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Correction reason (required)'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save correction')),
        ],
      ),
    );
    if (saved == true) {
      try {
        await widget.repository.correctQuantity(
          purchaseId: record.id!,
          correctedQuantity: quantity.text,
          reason: reason.text,
        );
        if (mounted) setState(_reload);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Quantity correction save nahi hui: $error')),
          );
        }
      }
    }
    quantity.dispose();
    reason.dispose();
  }

  Future<void> _quantityHistory(PurchaseRecord record) async {
    final history = await widget.repository.quantityCorrectionHistory(record.id!);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kharid quantity history'),
        content: SizedBox(
          width: double.maxFinite,
          child: history.isEmpty
              ? const Text('Quantity ki koi correction nahi hui.')
              : ListView(
                  shrinkWrap: true,
                  children: history.map((item) {
                    final previous = item['previous_quantity_milli'] as int;
                    final corrected = item['corrected_quantity_milli'] as int;
                    final reason = item['reason'] as String;
                    final createdAt = item['created_at'] as String;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${(previous / 1000).toStringAsFixed(3)} → ${(corrected / 1000).toStringAsFixed(3)} ${record.unit}',
                      ),
                      subtitle: Text('$reason\n$createdAt'),
                    );
                  }).toList(),
                ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> _history(PurchaseRecord record) async {
    final history = await widget.repository.correctionHistory(record.id!);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kharid correction history'),
        content: SizedBox(
          width: double.maxFinite,
          child: history.isEmpty
              ? const Text('Is kharid ki koi correction nahi hui.')
              : ListView(
                  shrinkWrap: true,
                  children: history.map((item) {
                    final previous = item['previous_value'] as int;
                    final corrected = item['corrected_value'] as int;
                    final reason = item['reason'] as String;
                    final createdAt = item['created_at'] as String;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'PKR ${formatPaisa(previous)} → PKR ${formatPaisa(corrected)}',
                      ),
                      subtitle: Text('$reason\n$createdAt'),
                    );
                  }).toList(),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kharid register')),
      body: FutureBuilder<List<PurchaseRecord>>(
        future: _records,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Register load nahi ho saka.'));
          }
          final records = snapshot.data ?? [];
          if (records.isEmpty) {
            return const Center(
              child: Text('Abhi koi kharid record mojood nahi.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: records.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final record = records[index];
              final correctionLabel = record.correctionCount == 0
                  ? ''
                  : '\n${record.correctionCount} correction(s)';
              return Card(
                child: ListTile(
                  title: Text(
                    record.supplier,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${record.variety} • ${record.quantity} ${record.unit} × PKR ${record.rate}'
                    '$correctionLabel',
                  ),
                  isThreeLine: record.correctionCount > 0,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'PKR ${formatPaisa(record.currentTotalPaisa)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'correct') _correct(record);
                          if (value == 'history') _history(record);
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'correct',
                            child: Text('Correct purchase amount'),
                          ),
                          PopupMenuItem(
                            value: 'history',
                            child: Text('Correction history'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class PurchaseEntryPage extends StatefulWidget {
  const PurchaseEntryPage({super.key, required this.repository});

  final PurchaseRepository repository;

  @override
  State<PurchaseEntryPage> createState() => _PurchaseEntryPageState();
}

class _PurchaseEntryPageState extends State<PurchaseEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _supplierController = TextEditingController();
  final _varietyController = TextEditingController();
  final _quantityController = TextEditingController();
  final _rateController = TextEditingController();
  String _unit = 'Maund';

  int? get _totalPaisa => calculatePurchaseTotalPaisa(
        _quantityController.text, _rateController.text);


  @override
  void dispose() {
    _supplierController.dispose();
    _varietyController.dispose();
    _quantityController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  String? _requiredText(String? value) =>
      value == null || value.trim().isEmpty ? 'Yeh maloomat zaroori hai' : null;

  String? _positiveNumber(String? value) {
    final number = parseScaledNumber(value?.trim() ?? '', scale: 3);
    if (number == null || number <= 0) {
      return 'Sahi number likhein (zero se bara)';
    }
    return null;
  }

  String? _nonNegativeNumber(String? value) {
    final number = parseScaledNumber(value?.trim() ?? '', scale: 2);
    if (number == null) {
      return 'Sahi rate likhein';
    }
    return null;
  }

  Future<void> _confirmEntry() async {
    if (!_formKey.currentState!.validate()) return;
    final totalPaisa = _totalPaisa!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kharid ki tasdeeq'),
        content: Text(
          'Supplier: ${_supplierController.text.trim()}\n'
          'Variety: ${_varietyController.text.trim()}\n'
          'Wazan: ${_quantityController.text.trim()} $_unit\n'
          'Rate: PKR ${_rateController.text.trim()} per $_unit\n'
          'Kul raqam: PKR ${formatPaisa(totalPaisa)}\n\n'
          'Kya yeh tafseel bilkul durust hai?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Wapas jao'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Haan, tasdeeq'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await widget.repository.savePurchase(
        supplier: _supplierController.text,
        variety: _varietyController.text,
        quantity: _quantityController.text,
        unit: _unit,
        rate: _rateController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kharid phone ke local register mein save ho gayi.')),
      );
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Record save nahi ho saka. Dobara koshish karein.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nayi paddy kharid')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
            const Text(
              'Munshi ko kharid ki tafseel dein',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _supplierController,
              decoration: const InputDecoration(
                labelText: 'Supplier / Bechnay walay ka naam',
                border: OutlineInputBorder(),
              ),
              validator: _requiredText,
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _varietyController,
              decoration: const InputDecoration(
                labelText: 'Paddy variety / Qisam',
                border: OutlineInputBorder(),
              ),
              validator: _requiredText,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _unit,
              decoration: const InputDecoration(
                labelText: 'Wazan ki unit',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'Maund', child: Text('Maund')),
                DropdownMenuItem(value: 'Kg', child: Text('Kilogram (Kg)')),
                DropdownMenuItem(value: 'Bora', child: Text('Bora / Bag')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _unit = value);
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const ValueKey('quantity'),
              controller: _quantityController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Quantity ($_unit)',
                border: const OutlineInputBorder(),
              ),
              validator: _positiveNumber,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const ValueKey('rate'),
              controller: _rateController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Rate (PKR per $_unit)',
                border: const OutlineInputBorder(),
              ),
              validator: _nonNegativeNumber,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Kul raqam',
                        style: TextStyle(fontSize: 16)),
                    const SizedBox(height: 6),
                    Text(
                      _totalPaisa == null
                          ? 'Quantity aur rate likhein'
                          : 'PKR ${formatPaisa(_totalPaisa!)}',
                      key: const ValueKey('purchase-total'),
                      style: const TextStyle(
                          fontSize: 25, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Hisab: quantity × rate. Maund, Kg aur Bora alag units hain; conversion abhi set nahi.',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _confirmEntry,
              icon: const Icon(Icons.verified),
              label: const Padding(
                padding: EdgeInsets.all(14),
                child: Text('Tafseel check aur tasdeeq karein',
                    style: TextStyle(fontSize: 17)),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Tasdeeq ke baad record is phone ke local database mein save hota hai.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, fontSize: 13),
            ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
