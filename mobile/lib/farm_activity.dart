import 'package:flutter/material.dart';

import 'local_store.dart';

String _activityLabel(String kind) => switch (kind) {
  'irrigation' => 'Aabpashi',
  'input' => 'Khaad / spray',
  'harvest' => 'Katai / paidawar',
  _ => kind,
};

class FarmActivityPage extends StatefulWidget {
  const FarmActivityPage({super.key, required this.workspaceId});
  final String workspaceId;

  @override
  State<FarmActivityPage> createState() => _FarmActivityPageState();
}

class _FarmActivityPageState extends State<FarmActivityPage> {
  late Future<List<CropSeason>> _crops;
  List<Map<String, Object?>> _activities = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _crops = PaddyLocalStore.instance.cropSeasons(widget.workspaceId);
    _load();
  }

  Future<void> _load() async {
    final rows = await PaddyLocalStore.instance.farmActivities(
      widget.workspaceId,
    );
    if (!mounted) return;
    setState(() {
      _activities = rows;
      _loading = false;
    });
  }

  Future<void> _add() async {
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
        builder: (_) => _FarmActivityEntryPage(
          workspaceId: widget.workspaceId,
          crops: crops,
        ),
      ),
    );
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Khet ki rozana activities')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _add,
      icon: const Icon(Icons.add),
      label: const Text('Naya record'),
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _activities.isEmpty
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Abhi aabpashi, khaad/spray ya katai ka record nahi. '
                'Naya record add karke shuru karein.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
            itemCount: _activities.length,
            itemBuilder: (context, index) {
              final row = _activities[index];
              final kind = row['kind']! as String;
              final quantity = row['quantity'] as num?;
              final cost = (row['cost_paisa']! as num).toInt() / 100;
              final date = DateTime.parse(row['happened_at']! as String)
                  .toLocal();
              final detail = [
                row['crop'] as String? ?? '',
                row['plot_name'] as String? ?? '',
                '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}',
              ].where((part) => part.isNotEmpty).join(' · ');
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Icon(switch (kind) {
                      'irrigation' => Icons.water_drop_outlined,
                      'input' => Icons.grass,
                      _ => Icons.agriculture,
                    }),
                  ),
                  title: Text('${_activityLabel(kind)}: ${row['title']}'),
                  subtitle: Text(
                    detail +
                        (quantity == null
                            ? ''
                            : '\n${quantity} ${row['unit']}') +
                        (row['notes'] == '' ? '' : '\n${row['notes']}'),
                  ),
                  isThreeLine: quantity != null || row['notes'] != '',
                  trailing: cost > 0
                      ? Text('Rs ${cost.toStringAsFixed(0)}')
                      : null,
                ),
              );
            },
          ),
  );
}

class _FarmActivityEntryPage extends StatefulWidget {
  const _FarmActivityEntryPage({
    required this.workspaceId,
    required this.crops,
  });
  final String workspaceId;
  final List<CropSeason> crops;

  @override
  State<_FarmActivityEntryPage> createState() => _FarmActivityEntryPageState();
}

class _FarmActivityEntryPageState extends State<_FarmActivityEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _quantity = TextEditingController();
  final _cost = TextEditingController();
  final _notes = TextEditingController();
  String _kind = 'irrigation';
  String _unit = 'Hour';
  late String _cropId;
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _cropId = widget.crops.first.id;
  }

  @override
  void dispose() {
    _title.dispose();
    _quantity.dispose();
    _cost.dispose();
    _notes.dispose();
    super.dispose();
  }

  String get _titleHint => switch (_kind) {
    'irrigation' => 'Pani ka tareeqa (tube well, canal...)',
    'input' => 'Khaad / spray ka naam',
    _ => 'Paidawar ya katai ki tafseel',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Naya activity record')),
    body: Form(
      key: _formKey,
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
          DropdownButtonFormField<String>(
            initialValue: _kind,
            decoration: const InputDecoration(
              labelText: 'Record ki qisam',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'irrigation',
                child: Text('Aabpashi / pani'),
              ),
              DropdownMenuItem(
                value: 'input',
                child: Text('Khaad / spray / dawa'),
              ),
              DropdownMenuItem(
                value: 'harvest',
                child: Text('Katai / paidawar'),
              ),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _kind = value;
                  _unit = value == 'irrigation' ? 'Hour' : 'Kg';
                  _quantity.clear();
                  _title.clear();
                });
              }
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _title,
            decoration: InputDecoration(
              labelText: _titleHint,
              border: const OutlineInputBorder(),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Is record ki tafseel likhein'
                : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _quantity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: _kind == 'harvest'
                  ? 'Paidawar ki miqdar (zaroori)'
                  : 'Miqdar (optional)',
              border: const OutlineInputBorder(),
            ),
            validator: (value) {
              if (_kind == 'harvest' &&
                  (value == null || value.trim().isEmpty)) {
                return 'Paidawar ki miqdar likhein';
              }
              if (value != null && value.trim().isNotEmpty) {
                final number = double.tryParse(value.trim());
                if (number == null || !number.isFinite || number <= 0) {
                  return 'Miqdar zero se zyada honi chahiye';
                }
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _unit,
            decoration: const InputDecoration(
              labelText: 'Miqdar ki unit',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'Hour', child: Text('Hour')),
              DropdownMenuItem(value: 'Acre', child: Text('Acre')),
              DropdownMenuItem(value: 'Kg', child: Text('Kg')),
              DropdownMenuItem(value: 'Maund', child: Text('Maund')),
              DropdownMenuItem(value: 'Bora', child: Text('Bora')),
              DropdownMenuItem(value: 'Litre', child: Text('Litre')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _unit = value);
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _cost,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Kharcha (Rs, optional)',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) return null;
              final number = double.tryParse(value.trim());
              return number == null || !number.isFinite || number < 0
                  ? 'Kharcha durust likhein'
                  : null;
            },
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () async {
              final selected = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (selected != null) setState(() => _date = selected);
            },
            icon: const Icon(Icons.calendar_month),
            label: Text(
              'Tareekh: ${_date.toLocal().toString().split(' ').first}',
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _notes,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Mazeed notes (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving
                ? null
                : () async {
                    if (!_formKey.currentState!.validate()) return;
                    setState(() => _saving = true);
                    try {
                      await PaddyLocalStore.instance.addFarmActivity(
                        id: DateTime.now().microsecondsSinceEpoch.toString(),
                        workspaceId: widget.workspaceId,
                        cropSeasonId: _cropId,
                        kind: _kind,
                        title: _title.text,
                        quantity: _quantity.text.trim().isEmpty
                            ? null
                            : double.parse(_quantity.text.trim()),
                        unit: _unit,
                        cost: _cost.text.trim().isEmpty
                            ? 0
                            : double.parse(_cost.text.trim()),
                        notes: _notes.text,
                        happenedAt: _date,
                      );
                      if (mounted) Navigator.pop(context, true);
                    } catch (error) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(error.toString())),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
            child: Text(_saving ? 'Save ho raha hai...' : 'Record save karein'),
          ),
        ],
      ),
    ),
  );
}
