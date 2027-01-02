import 'package:flutter/material.dart';

import 'local_store.dart';

class FarmReceivablesPage extends StatefulWidget {
  const FarmReceivablesPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<FarmReceivablesPage> createState() => _FarmReceivablesPageState();
}

class _FarmReceivablesPageState extends State<FarmReceivablesPage> {
  bool _loading = true;
  List<Map<String, Object?>> _rows = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await PaddyLocalStore.instance.farmCropReceivables(
      widget.workspaceId,
    );
    if (!mounted) return;
    setState(() {
      _rows = rows;
      _loading = false;
    });
  }

  int get _totalDue => _rows.fold<int>(
    0,
    (sum, row) => sum + (row['due_paisa']! as num).toInt(),
  );

  String _money(Object? paisa) =>
      'Rs ${(((paisa as num?)?.toInt() ?? 0) / 100).toStringAsFixed(2)}';

  Future<void> _collect(Map<String, Object?> row) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final due = (row['due_paisa']! as num).toInt() / 100;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Wasooli darj karein'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${row['buyer']} · Baqi: Rs ${due.toStringAsFixed(2)}'),
              const SizedBox(height: 12),
              TextFormField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Wasool raqam (Rs)',
                ),
                validator: (value) {
                  final amount = double.tryParse(value?.trim() ?? '');
                  if (amount == null || !amount.isFinite || amount <= 0)
                    return 'Sahi raqam likhein';
                  if (amount > due) return 'Baqi raqam se zyada nahi ho sakti';
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Wasooli save karein'),
          ),
        ],
      ),
    );
    if (saved != true) {
      controller.dispose();
      return;
    }
    try {
      await PaddyLocalStore.instance.receiveFarmCropSalePayment(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        workspaceId: widget.workspaceId,
        cropSaleId: row['sale_id']! as String,
        amount: double.parse(controller.text.trim()),
        paidAt: DateTime.now(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Wasooli record ho gayi.')),
        );
        await _load();
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      controller.dispose();
    }
  }

  Future<void> _history(Map<String, Object?> row) async {
    final entries = await PaddyLocalStore.instance.farmCropSalePaymentHistory(
      widget.workspaceId,
      row['sale_id']! as String,
    );
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: 360,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Payment history — ${row['buyer']}',
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
              ),
              Expanded(
                child: entries.isEmpty
                    ? const Center(child: Text('Payment history mojood nahi.'))
                    : ListView.builder(
                        itemCount: entries.length,
                        itemBuilder: (_, index) {
                          final entry = entries[index];
                          final date = DateTime.parse(
                            entry['paid_at']! as String,
                          ).toLocal();
                          return ListTile(
                            leading: const Icon(Icons.payments_outlined),
                            title: Text(_money(entry['amount_paisa'])),
                            subtitle: Text(date.toString().split('.').first),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Buyer baqaya / wasooli')),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Total baqaya wasooli'),
                        const SizedBox(height: 6),
                        Text(
                          _money(_totalDue),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_rows.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('Kisi buyer ka baqaya nahi hai.'),
                    ),
                  ),
                for (final row in _rows)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${row['buyer']} · ${row['crop']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            '${row['plot_name']} · ${row['season']} · ${row['quantity']} ${row['unit']}',
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Total: ${_money(row['total_paisa'])}'),
                              Text('Wasool: ${_money(row['paid_paisa'])}'),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Baqaya: ${_money(row['due_paisa'])}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Row(
                            children: [
                              TextButton.icon(
                                onPressed: () => _history(row),
                                icon: const Icon(Icons.history),
                                label: const Text('History'),
                              ),
                              const Spacer(),
                              FilledButton.tonalIcon(
                                onPressed: () => _collect(row),
                                icon: const Icon(Icons.payments),
                                label: const Text('Wasooli'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
  );
}
