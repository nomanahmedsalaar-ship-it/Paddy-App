import 'package:flutter/material.dart';

import 'local_store.dart';
import 'farm_receivables.dart';
import 'farm_report_details.dart';

class FarmSalesPage extends StatefulWidget {
  const FarmSalesPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<FarmSalesPage> createState() => _FarmSalesPageState();
}

class _FarmSalesPageState extends State<FarmSalesPage> {
  bool _loading = true;
  List<Map<String, Object?>> _reports = [];
  List<Map<String, Object?>> _sales = [];
  late Future<List<CropSeason>> _crops;

  @override
  void initState() {
    super.initState();
    _crops = PaddyLocalStore.instance.cropSeasons(widget.workspaceId);
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      PaddyLocalStore.instance.farmSeasonProfit(widget.workspaceId),
      PaddyLocalStore.instance.farmCropSales(widget.workspaceId),
    ]);
    if (!mounted) return;
    setState(() {
      _reports = results[0];
      _sales = results[1];
      _loading = false;
    });
  }

  Future<void> _addSale() async {
    final crops = await _crops;
    if (!mounted) return;
    if (crops.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pehle fasal / season add karein.')),
      );
      return;
    }
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            _FarmCropSaleEntry(workspaceId: widget.workspaceId, crops: crops),
      ),
    );
    if (saved == true) await _load();
  }

  String _money(Object? paisa) => 'Rs ${((paisa as num?)?.toInt() ?? 0) / 100}';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Fasal ki sale aur munafa')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _addSale,
      icon: const Icon(Icons.add_shopping_cart),
      label: const Text('Fasal bechein'),
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
              children: [
                FilledButton.tonalIcon(
                  onPressed: () async {
                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FarmReceivablesPage(
                          workspaceId: widget.workspaceId,
                        ),
                      ),
                    );
                    await _load();
                  },
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: const Text('Buyer baqaya aur wasooli manage karein'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FarmDetailedReportPage(
                        workspaceId: widget.workspaceId,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.analytics_outlined),
                  label: const Text('Tafseeli report aur Excel CSV'),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Season-wise hisaab',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Munafa = sale ki kul raqam − darj shuda farming kharcha.',
                ),
                if (_reports.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Report ke liye pehle fasal / season add karein.',
                      ),
                    ),
                  ),
                for (final row in _reports)
                  Builder(
                    builder: (context) {
                      final sales = (row['sales_paisa']! as num).toInt();
                      final expense = (row['expense_paisa']! as num).toInt();
                      final profit = sales - expense;
                      final receivable = (row['receivable_paisa']! as num)
                          .toInt();
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${row['crop']} · ${row['plot_name']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                              Text('${row['season']} season'),
                              const Divider(),
                              _line('Kul sale', sales),
                              _line('Kul kharcha', expense),
                              _line('Abhi wasool hona hai', receivable),
                              const Divider(),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Andazati munafa / nuqsan',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    _money(profit),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                      color: profit >= 0
                                          ? Colors.green
                                          : Colors.red,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 16),
                const Text(
                  'Fasal ki sale history',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                if (_sales.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Abhi koi fasal sale record nahi hui.'),
                    ),
                  ),
                for (final row in _sales)
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.local_shipping_outlined),
                      ),
                      title: Text('${row['buyer']} · ${row['crop']}'),
                      subtitle: Text(
                        '${row['quantity']} ${row['unit']} × Rs ${((row['rate_paisa']! as num).toInt() / 100).toStringAsFixed(2)}'
                        '\n${row['plot_name']} · ${row['season']}',
                      ),
                      isThreeLine: true,
                      trailing: Text(
                        _money(row['total_paisa']),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
          ),
  );

  Widget _line(String label, int paisa) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [Text(label), Text(_money(paisa))],
    ),
  );
}

class _FarmCropSaleEntry extends StatefulWidget {
  const _FarmCropSaleEntry({required this.workspaceId, required this.crops});
  final String workspaceId;
  final List<CropSeason> crops;
  @override
  State<_FarmCropSaleEntry> createState() => _FarmCropSaleEntryState();
}

class _FarmCropSaleEntryState extends State<_FarmCropSaleEntry> {
  final _form = GlobalKey<FormState>();
  final _buyer = TextEditingController();
  final _quantity = TextEditingController();
  final _rate = TextEditingController();
  final _paid = TextEditingController(text: '0');
  late String _cropId;
  String _unit = 'Maund';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _cropId = widget.crops.first.id;
  }

  @override
  void dispose() {
    _buyer.dispose();
    _quantity.dispose();
    _rate.dispose();
    _paid.dispose();
    super.dispose();
  }

  double? get _total {
    final q = double.tryParse(_quantity.text);
    final r = double.tryParse(_rate.text);
    if (q == null || r == null || !q.isFinite || !r.isFinite || q <= 0 || r < 0)
      return null;
    return (q * r * 100).round() / 100;
  }

  String? _positive(String? value) {
    final n = double.tryParse(value?.trim() ?? '');
    return n == null || !n.isFinite || n <= 0
        ? 'Zero se zyada sahi quantity likhein'
        : null;
  }

  String? _rateValid(String? value) {
    final n = double.tryParse(value?.trim() ?? '');
    return n == null || !n.isFinite || n < 0 ? 'Sahi rate likhein' : null;
  }

  String? _paidValid(String? value) {
    final n = double.tryParse(value?.trim() ?? '');
    if (n == null || !n.isFinite || n < 0) return 'Sahi wasooli likhein';
    if (_total != null && n > _total!) return 'Wasooli total sale se zyada hai';
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await PaddyLocalStore.instance.addFarmCropSale(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        workspaceId: widget.workspaceId,
        cropSeasonId: _cropId,
        buyer: _buyer.text,
        quantity: double.parse(_quantity.text.trim()),
        unit: _unit,
        rate: double.parse(_rate.text.trim()),
        paid: double.parse(_paid.text.trim()),
        soldAt: DateTime.now(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Fasal ki sale darj karein')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _cropId,
            decoration: const InputDecoration(
              labelText: 'Fasal / season',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final crop in widget.crops)
                DropdownMenuItem(
                  value: crop.id,
                  child: Text('${crop.crop} · ${crop.plotName}'),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _cropId = value);
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _buyer,
            decoration: const InputDecoration(
              labelText: 'Buyer / khareedaar',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Buyer ka naam likhein' : null,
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
              DropdownMenuItem(value: 'Kg', child: Text('Kg')),
              DropdownMenuItem(value: 'Bora', child: Text('Bora')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _unit = v);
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
            validator: _positive,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Rate (Rs per $_unit)',
              border: const OutlineInputBorder(),
            ),
            validator: _rateValid,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _paid,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Abhi wasool raqam (Rs)',
              border: OutlineInputBorder(),
            ),
            validator: _paidValid,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _total == null
                    ? 'Quantity aur rate likhein'
                    : 'Kul sale: Rs ${_total!.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Save ho raha hai...' : 'Sale save karein'),
          ),
        ],
      ),
    ),
  );
}
