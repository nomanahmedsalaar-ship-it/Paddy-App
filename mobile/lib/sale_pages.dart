import 'package:flutter/material.dart';

import 'data/party_record.dart';
import 'data/party_repository.dart';
import 'data/purchase_record.dart';
import 'data/sale_record.dart';
import 'data/sale_repository.dart';

class SaleRegisterPage extends StatefulWidget {
  const SaleRegisterPage({super.key, required this.repository});

  final SaleRepository repository;

  @override
  State<SaleRegisterPage> createState() => _SaleRegisterPageState();
}

class _SaleRegisterPageState extends State<SaleRegisterPage> {
  late Future<List<SaleRecord>> _sales;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _sales = widget.repository.listSales();

  Future<void> _correct(SaleRecord sale) async {
    final amount = TextEditingController(
      text: formatPaisa(sale.currentTotalPaisa),
    );
    final reason = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sale amount correction'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Correct total (PKR)'),
          ),
          TextField(
            controller: reason,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Correction reason (required)'),
          ),
        ]),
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
          saleId: sale.id!,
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

  Future<void> _correctQuantity(SaleRecord sale) async {
    final quantity = TextEditingController(
      text: (sale.currentQuantityMilli / 1000).toStringAsFixed(3).replaceFirst(RegExp(r'0+
    final history = await widget.repository.correctionHistory(sale.id!);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sale correction history'),
        content: SizedBox(
          width: double.maxFinite,
          child: history.isEmpty
              ? const Text('Is sale ki koi correction nahi hui.')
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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Farokht register')),
        body: FutureBuilder<List<SaleRecord>>(
          future: _sales,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(child: Text('Farokht register load nahi ho saka.'));
            }
            final sales = snapshot.data ?? [];
            if (sales.isEmpty) {
              return const Center(child: Text('Abhi koi farokht record mojood nahi.'));
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: sales.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final sale = sales[index];
                final correctionLabel = sale.correctionCount + sale.quantityCorrectionCount == 0
                    ? ''
                    : '\n${sale.correctionCount} amount, ${sale.quantityCorrectionCount} quantity correction(s)';
                return Card(
                  child: ListTile(
                    title: Text(sale.buyer,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      '${sale.variety} • ${(sale.currentQuantityMilli / 1000).toStringAsFixed(3)} ${sale.unit} × PKR ${sale.rate}$correctionLabel',
                    ),
                    isThreeLine: sale.correctionCount + sale.quantityCorrectionCount > 0,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'PKR ${formatPaisa(sale.currentTotalPaisa)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'correct') _correct(sale);
                            if (value == 'history') _history(sale);
                            if (value == 'quantity') _correctQuantity(sale);
                            if (value == 'quantity_history') _quantityHistory(sale);
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'correct', child: Text('Correct sale amount')),
                            PopupMenuItem(value: 'history', child: Text('Amount correction history')),
                            PopupMenuItem(value: 'quantity', child: Text('Correct quantity')),
                            PopupMenuItem(value: 'quantity_history', child: Text('Quantity correction history')),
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

class SaleEntryPage extends StatefulWidget {
  const SaleEntryPage({
    super.key,
    required this.repository,
    required this.partyRepository,
  });

  final SaleRepository repository;
  final PartyRepository partyRepository;

  @override
  State<SaleEntryPage> createState() => _SaleEntryPageState();
}

class _SaleEntryPageState extends State<SaleEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _variety = TextEditingController();
  final _quantity = TextEditingController();
  final _rate = TextEditingController();
  late Future<List<PartyRecord>> _partiesFuture;
  List<PartyRecord> _buyers = [];
  int? _partyId;
  String _unit = 'Maund';
  bool _saving = false;

  int? get _totalPaisa => calculatePurchaseTotalPaisa(_quantity.text, _rate.text);

  @override
  void initState() {
    super.initState();
    _partiesFuture = widget.partyRepository.listParties();
  }

  @override
  void dispose() {
    _variety.dispose();
    _quantity.dispose();
    _rate.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Yeh maloomat zaroori hai' : null;

  String? _validQuantity(String? value) {
    final parsed = parseScaledNumber(value?.trim() ?? '', scale: 3);
    return parsed == null || parsed <= 0
        ? 'Sahi quantity likhein'
        : null;
  }

  String? _validRate(String? value) {
    final parsed = parseScaledNumber(value?.trim() ?? '', scale: 2);
    return parsed == null || parsed <= 0 ? 'Rate zero se zyada likhein' : null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving || _partyId == null) return;
    final buyer = _buyers.firstWhere((party) => party.id == _partyId);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Farokht ki tasdeeq'),
        content: Text(
          'Buyer: ${buyer.name}\n'
          'Qisam: ${_variety.text.trim()}\n'
          'Quantity: ${_quantity.text.trim()} $_unit\n'
          'Rate: PKR ${_rate.text.trim()} per $_unit\n'
          'Total: PKR ${formatPaisa(_totalPaisa!)}\n\n'
          'Tasdeeq par buyer ke Khata mein raqam add hogi.',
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
    setState(() => _saving = true);
    try {
      await widget.repository.saveSale(
        partyId: buyer.id!,
        buyer: buyer.name,
        variety: _variety.text,
        quantity: _quantity.text,
        unit: _unit,
        rate: _rate.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Farokht aur buyer ka Khata save ho gaya.')),
      );
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Farokht save nahi ho saki. Buyer aur Khata check karein.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Nayi paddy farokht')),
        body: FutureBuilder<List<PartyRecord>>(
          future: _partiesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(child: Text('Customer list load nahi ho saki.'));
            }
            _buyers = (snapshot.data ?? [])
                .where((party) => party.category == 'Customer' || party.category == 'Both')
                .toList(growable: false);
            if (_buyers.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Farokht se pehle Khata mein Customer ya Both category ka party add karein.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            _partyId ??= _buyers.first.id;
            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  DropdownButtonFormField<int>(
                    value: _partyId,
                    decoration: const InputDecoration(
                      labelText: 'Customer / Buyer',
                      border: OutlineInputBorder(),
                    ),
                    items: _buyers
                        .map((party) => DropdownMenuItem<int>(
                              value: party.id,
                              child: Text(party.name),
                            ))
                        .toList(),
                    onChanged: (value) => setState(() => _partyId = value),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _variety,
                    decoration: const InputDecoration(
                      labelText: 'Paddy variety / Qisam',
                      border: OutlineInputBorder(),
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: _unit,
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
                    controller: _quantity,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Quantity ($_unit)',
                      border: const OutlineInputBorder(),
                    ),
                    validator: _validQuantity,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Rate (PKR per $_unit)',
                      border: const OutlineInputBorder(),
                    ),
                    validator: _validRate,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: ListTile(
                      title: const Text('Kul farokht'),
                      subtitle: Text(_totalPaisa == null
                          ? 'Quantity aur rate likhein'
                          : 'PKR ${formatPaisa(_totalPaisa!)}'),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Save ho raha hai...' : 'Tasdeeq aur save karein'),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Save honay par customer ke Khata mein poori raqam lenay ke taur par add hogi.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                ],
              ),
            );
          },
        ),
      );
}
), '').replaceFirst(RegExp(r'\.
    final history = await widget.repository.correctionHistory(sale.id!);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sale correction history'),
        content: SizedBox(
          width: double.maxFinite,
          child: history.isEmpty
              ? const Text('Is sale ki koi correction nahi hui.')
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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Farokht register')),
        body: FutureBuilder<List<SaleRecord>>(
          future: _sales,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(child: Text('Farokht register load nahi ho saka.'));
            }
            final sales = snapshot.data ?? [];
            if (sales.isEmpty) {
              return const Center(child: Text('Abhi koi farokht record mojood nahi.'));
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: sales.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final sale = sales[index];
                final correctionLabel = sale.correctionCount == 0
                    ? ''
                    : '\n${sale.correctionCount} correction(s)';
                return Card(
                  child: ListTile(
                    title: Text(sale.buyer,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      '${sale.variety} • ${sale.quantity} ${sale.unit} × PKR ${sale.rate}$correctionLabel',
                    ),
                    isThreeLine: sale.correctionCount > 0,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'PKR ${formatPaisa(sale.currentTotalPaisa)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'correct') _correct(sale);
                            if (value == 'history') _history(sale);
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'correct', child: Text('Correct sale amount')),
                            PopupMenuItem(value: 'history', child: Text('Correction history')),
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

class SaleEntryPage extends StatefulWidget {
  const SaleEntryPage({
    super.key,
    required this.repository,
    required this.partyRepository,
  });

  final SaleRepository repository;
  final PartyRepository partyRepository;

  @override
  State<SaleEntryPage> createState() => _SaleEntryPageState();
}

class _SaleEntryPageState extends State<SaleEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _variety = TextEditingController();
  final _quantity = TextEditingController();
  final _rate = TextEditingController();
  late Future<List<PartyRecord>> _partiesFuture;
  List<PartyRecord> _buyers = [];
  int? _partyId;
  String _unit = 'Maund';
  bool _saving = false;

  int? get _totalPaisa => calculatePurchaseTotalPaisa(_quantity.text, _rate.text);

  @override
  void initState() {
    super.initState();
    _partiesFuture = widget.partyRepository.listParties();
  }

  @override
  void dispose() {
    _variety.dispose();
    _quantity.dispose();
    _rate.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Yeh maloomat zaroori hai' : null;

  String? _validQuantity(String? value) {
    final parsed = parseScaledNumber(value?.trim() ?? '', scale: 3);
    return parsed == null || parsed <= 0
        ? 'Sahi quantity likhein'
        : null;
  }

  String? _validRate(String? value) {
    final parsed = parseScaledNumber(value?.trim() ?? '', scale: 2);
    return parsed == null || parsed <= 0 ? 'Rate zero se zyada likhein' : null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving || _partyId == null) return;
    final buyer = _buyers.firstWhere((party) => party.id == _partyId);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Farokht ki tasdeeq'),
        content: Text(
          'Buyer: ${buyer.name}\n'
          'Qisam: ${_variety.text.trim()}\n'
          'Quantity: ${_quantity.text.trim()} $_unit\n'
          'Rate: PKR ${_rate.text.trim()} per $_unit\n'
          'Total: PKR ${formatPaisa(_totalPaisa!)}\n\n'
          'Tasdeeq par buyer ke Khata mein raqam add hogi.',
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
    setState(() => _saving = true);
    try {
      await widget.repository.saveSale(
        partyId: buyer.id!,
        buyer: buyer.name,
        variety: _variety.text,
        quantity: _quantity.text,
        unit: _unit,
        rate: _rate.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Farokht aur buyer ka Khata save ho gaya.')),
      );
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Farokht save nahi ho saki. Buyer aur Khata check karein.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Nayi paddy farokht')),
        body: FutureBuilder<List<PartyRecord>>(
          future: _partiesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(child: Text('Customer list load nahi ho saki.'));
            }
            _buyers = (snapshot.data ?? [])
                .where((party) => party.category == 'Customer' || party.category == 'Both')
                .toList(growable: false);
            if (_buyers.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Farokht se pehle Khata mein Customer ya Both category ka party add karein.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            _partyId ??= _buyers.first.id;
            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  DropdownButtonFormField<int>(
                    value: _partyId,
                    decoration: const InputDecoration(
                      labelText: 'Customer / Buyer',
                      border: OutlineInputBorder(),
                    ),
                    items: _buyers
                        .map((party) => DropdownMenuItem<int>(
                              value: party.id,
                              child: Text(party.name),
                            ))
                        .toList(),
                    onChanged: (value) => setState(() => _partyId = value),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _variety,
                    decoration: const InputDecoration(
                      labelText: 'Paddy variety / Qisam',
                      border: OutlineInputBorder(),
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: _unit,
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
                    controller: _quantity,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Quantity ($_unit)',
                      border: const OutlineInputBorder(),
                    ),
                    validator: _validQuantity,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Rate (PKR per $_unit)',
                      border: const OutlineInputBorder(),
                    ),
                    validator: _validRate,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: ListTile(
                      title: const Text('Kul farokht'),
                      subtitle: Text(_totalPaisa == null
                          ? 'Quantity aur rate likhein'
                          : 'PKR ${formatPaisa(_totalPaisa!)}'),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Save ho raha hai...' : 'Tasdeeq aur save karein'),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Save honay par customer ke Khata mein poori raqam lenay ke taur par add hogi.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                ],
              ),
            );
          },
        ),
      );
}
), ''),
    );
    final reason = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sale quantity correction'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: quantity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Correct quantity (${sale.unit})'),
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
          saleId: sale.id!,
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

  Future<void> _quantityHistory(SaleRecord sale) async {
    final history = await widget.repository.quantityCorrectionHistory(sale.id!);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sale quantity history'),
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
                        '${(previous / 1000).toStringAsFixed(3)} → ${(corrected / 1000).toStringAsFixed(3)} ${sale.unit}',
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

  Future<void> _history(SaleRecord sale) async {
    final history = await widget.repository.correctionHistory(sale.id!);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sale correction history'),
        content: SizedBox(
          width: double.maxFinite,
          child: history.isEmpty
              ? const Text('Is sale ki koi correction nahi hui.')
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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Farokht register')),
        body: FutureBuilder<List<SaleRecord>>(
          future: _sales,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(child: Text('Farokht register load nahi ho saka.'));
            }
            final sales = snapshot.data ?? [];
            if (sales.isEmpty) {
              return const Center(child: Text('Abhi koi farokht record mojood nahi.'));
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: sales.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final sale = sales[index];
                final correctionLabel = sale.correctionCount == 0
                    ? ''
                    : '\n${sale.correctionCount} correction(s)';
                return Card(
                  child: ListTile(
                    title: Text(sale.buyer,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      '${sale.variety} • ${sale.quantity} ${sale.unit} × PKR ${sale.rate}$correctionLabel',
                    ),
                    isThreeLine: sale.correctionCount > 0,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'PKR ${formatPaisa(sale.currentTotalPaisa)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'correct') _correct(sale);
                            if (value == 'history') _history(sale);
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'correct', child: Text('Correct sale amount')),
                            PopupMenuItem(value: 'history', child: Text('Correction history')),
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

class SaleEntryPage extends StatefulWidget {
  const SaleEntryPage({
    super.key,
    required this.repository,
    required this.partyRepository,
  });

  final SaleRepository repository;
  final PartyRepository partyRepository;

  @override
  State<SaleEntryPage> createState() => _SaleEntryPageState();
}

class _SaleEntryPageState extends State<SaleEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _variety = TextEditingController();
  final _quantity = TextEditingController();
  final _rate = TextEditingController();
  late Future<List<PartyRecord>> _partiesFuture;
  List<PartyRecord> _buyers = [];
  int? _partyId;
  String _unit = 'Maund';
  bool _saving = false;

  int? get _totalPaisa => calculatePurchaseTotalPaisa(_quantity.text, _rate.text);

  @override
  void initState() {
    super.initState();
    _partiesFuture = widget.partyRepository.listParties();
  }

  @override
  void dispose() {
    _variety.dispose();
    _quantity.dispose();
    _rate.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Yeh maloomat zaroori hai' : null;

  String? _validQuantity(String? value) {
    final parsed = parseScaledNumber(value?.trim() ?? '', scale: 3);
    return parsed == null || parsed <= 0
        ? 'Sahi quantity likhein'
        : null;
  }

  String? _validRate(String? value) {
    final parsed = parseScaledNumber(value?.trim() ?? '', scale: 2);
    return parsed == null || parsed <= 0 ? 'Rate zero se zyada likhein' : null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving || _partyId == null) return;
    final buyer = _buyers.firstWhere((party) => party.id == _partyId);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Farokht ki tasdeeq'),
        content: Text(
          'Buyer: ${buyer.name}\n'
          'Qisam: ${_variety.text.trim()}\n'
          'Quantity: ${_quantity.text.trim()} $_unit\n'
          'Rate: PKR ${_rate.text.trim()} per $_unit\n'
          'Total: PKR ${formatPaisa(_totalPaisa!)}\n\n'
          'Tasdeeq par buyer ke Khata mein raqam add hogi.',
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
    setState(() => _saving = true);
    try {
      await widget.repository.saveSale(
        partyId: buyer.id!,
        buyer: buyer.name,
        variety: _variety.text,
        quantity: _quantity.text,
        unit: _unit,
        rate: _rate.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Farokht aur buyer ka Khata save ho gaya.')),
      );
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Farokht save nahi ho saki. Buyer aur Khata check karein.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Nayi paddy farokht')),
        body: FutureBuilder<List<PartyRecord>>(
          future: _partiesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(child: Text('Customer list load nahi ho saki.'));
            }
            _buyers = (snapshot.data ?? [])
                .where((party) => party.category == 'Customer' || party.category == 'Both')
                .toList(growable: false);
            if (_buyers.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Farokht se pehle Khata mein Customer ya Both category ka party add karein.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            _partyId ??= _buyers.first.id;
            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  DropdownButtonFormField<int>(
                    value: _partyId,
                    decoration: const InputDecoration(
                      labelText: 'Customer / Buyer',
                      border: OutlineInputBorder(),
                    ),
                    items: _buyers
                        .map((party) => DropdownMenuItem<int>(
                              value: party.id,
                              child: Text(party.name),
                            ))
                        .toList(),
                    onChanged: (value) => setState(() => _partyId = value),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _variety,
                    decoration: const InputDecoration(
                      labelText: 'Paddy variety / Qisam',
                      border: OutlineInputBorder(),
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: _unit,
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
                    controller: _quantity,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Quantity ($_unit)',
                      border: const OutlineInputBorder(),
                    ),
                    validator: _validQuantity,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Rate (PKR per $_unit)',
                      border: const OutlineInputBorder(),
                    ),
                    validator: _validRate,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: ListTile(
                      title: const Text('Kul farokht'),
                      subtitle: Text(_totalPaisa == null
                          ? 'Quantity aur rate likhein'
                          : 'PKR ${formatPaisa(_totalPaisa!)}'),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Save ho raha hai...' : 'Tasdeeq aur save karein'),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Save honay par customer ke Khata mein poori raqam lenay ke taur par add hogi.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                ],
              ),
            );
          },
        ),
      );
}
