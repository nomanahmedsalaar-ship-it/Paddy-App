import 'package:flutter/material.dart';

import 'data/party_record.dart';
import 'data/party_repository.dart';
import 'data/purchase_record.dart';
import 'data/sale_record.dart';
import 'data/sale_repository.dart';

class SaleRegisterPage extends StatelessWidget {
  const SaleRegisterPage({super.key, required this.repository});

  final SaleRepository repository;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Farokht register')),
        body: FutureBuilder<List<SaleRecord>>(
          future: repository.listSales(),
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
                return Card(
                  child: ListTile(
                    title: Text(sale.buyer,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      '${sale.variety} • ${sale.quantity} ${sale.unit} × PKR ${sale.rate}',
                    ),
                    trailing: Text(
                      'PKR ${formatPaisa(sale.totalPaisa)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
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
