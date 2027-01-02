import 'package:flutter/material.dart';

import 'local_store.dart';

class FarmInventoryPage extends StatefulWidget {
  const FarmInventoryPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<FarmInventoryPage> createState() => _FarmInventoryPageState();
}

class _FarmInventoryPageState extends State<FarmInventoryPage> {
  bool _loading = true;
  List<Map<String, Object?>> _stock = [];
  List<Map<String, Object?>> _history = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final values = await Future.wait([
      PaddyLocalStore.instance.farmInventory(widget.workspaceId),
      PaddyLocalStore.instance.farmInventoryHistory(widget.workspaceId),
    ]);
    if (!mounted) return;
    setState(() {
      _stock = values[0];
      _history = values[1];
      _loading = false;
    });
  }

  Future<void> _add() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            _FarmInventoryEntry(workspaceId: widget.workspaceId, stock: _stock),
      ),
    );
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Beej, khaad aur spray stock')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _add,
      icon: const Icon(Icons.add),
      label: const Text('Stock entry'),
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
              children: [
                const Text(
                  'Stock andar jama karein ya khet mein istemal hone par quantity bahar darj karein.',
                ),
                const SizedBox(height: 12),
                if (_stock.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Abhi inventory khali hai. Pehli stock entry add karein.',
                      ),
                    ),
                  ),
                for (final row in _stock)
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Icon(
                          _icon(row['category'] as String? ?? 'Other'),
                        ),
                      ),
                      title: Text(row['item_name'] as String? ?? ''),
                      subtitle: Text(
                        '${row['category']} · Andar: ${row['total_in']} · Istemal: ${row['total_out']}',
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('Mojood'),
                          Text(
                            '${(row['available'] as num).toStringAsFixed(2)} ${row['unit']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                const Text(
                  'Recent inventory entries',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
                if (_history.isEmpty)
                  const Text('Abhi koi movement record nahi.'),
                for (final row in _history.take(30))
                  Card(
                    child: ListTile(
                      leading: Icon(
                        row['movement'] == 'in'
                            ? Icons.add_circle_outline
                            : Icons.remove_circle_outline,
                        color: row['movement'] == 'in'
                            ? Colors.green
                            : Colors.orange,
                      ),
                      title: Text(row['item_name'] as String),
                      subtitle: Text(
                        '${row['category']} · ${(row['event_date'] as String).split('T').first}${(row['notes'] as String).isEmpty ? '' : ' · ${row['notes']}'}',
                      ),
                      trailing: Text(
                        '${row['movement'] == 'in' ? '+' : '−'}${row['quantity']} ${row['unit']}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
          ),
  );
  IconData _icon(String category) => switch (category) {
    'Seed' => Icons.grass,
    'Fertilizer' => Icons.compost,
    'Spray' => Icons.sanitizer,
    _ => Icons.inventory_2_outlined,
  };
}

class _FarmInventoryEntry extends StatefulWidget {
  const _FarmInventoryEntry({required this.workspaceId, required this.stock});
  final String workspaceId;
  final List<Map<String, Object?>> stock;
  @override
  State<_FarmInventoryEntry> createState() => _FarmInventoryEntryState();
}

class _FarmInventoryEntryState extends State<_FarmInventoryEntry> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _quantity = TextEditingController();
  final _cost = TextEditingController(text: '0');
  final _notes = TextEditingController();
  String _category = 'Seed', _movement = 'in', _unit = 'Bag';
  String? _cropSeasonId;
  List<CropSeason> _crops = [];
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    _loadCrops();
  }

  Future<void> _loadCrops() async {
    final rows = await PaddyLocalStore.instance.cropSeasons(widget.workspaceId);
    if (mounted) setState(() => _crops = rows);
  }

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _cost.dispose();
    _notes.dispose();
    super.dispose();
  }

  String? _positive(String? v) {
    final n = double.tryParse(v?.trim() ?? '');
    return n == null || !n.isFinite || n <= 0
        ? 'Zero se zyada quantity likhein'
        : null;
  }

  String? _costValid(String? v) {
    final n = double.tryParse(v?.trim() ?? '');
    return n == null || !n.isFinite || n < 0 ? 'Sahi cost likhein' : null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await PaddyLocalStore.instance.addFarmInventoryMovement(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        workspaceId: widget.workspaceId,
        itemName: _name.text,
        category: _category,
        movement: _movement,
        quantity: double.parse(_quantity.text),
        unit: _unit,
        unitCost: double.parse(_cost.text),
        eventDate: DateTime.now(),
        notes: _notes.text,
        cropSeasonId: _cropSeasonId ?? '',
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nayi inventory entry')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _movement,
            decoration: const InputDecoration(
              labelText: 'Entry ki qisam',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'in',
                child: Text('Stock andar / khareeda'),
              ),
              DropdownMenuItem(
                value: 'out',
                child: Text('Khet mein istemal / stock bahar'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _movement = v);
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Item ka naam (misal: DAP, Urea, Gandum seed)',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Item ka naam likhein' : null,
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(
              labelText: 'Category',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'Seed', child: Text('Beej')),
              DropdownMenuItem(value: 'Fertilizer', child: Text('Khaad')),
              DropdownMenuItem(value: 'Spray', child: Text('Spray / dawa')),
              DropdownMenuItem(value: 'Other', child: Text('Doosra')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _category = v);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _unit,
            decoration: const InputDecoration(
              labelText: 'Unit',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'Bag', child: Text('Bag / Bora')),
              DropdownMenuItem(value: 'Kg', child: Text('Kg')),
              DropdownMenuItem(value: 'Liter', child: Text('Liter')),
              DropdownMenuItem(value: 'Bottle', child: Text('Bottle')),
              DropdownMenuItem(value: 'Packet', child: Text('Packet')),
              DropdownMenuItem(value: 'Piece', child: Text('Piece')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _unit = v);
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _quantity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Quantity',
              border: OutlineInputBorder(),
            ),
            validator: _positive,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _cost,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Per unit khareed cost (Rs) — optional',
              border: OutlineInputBorder(),
            ),
            validator: _costValid,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notes,
            decoration: const InputDecoration(
              labelText: 'Notes / kis khet mein istemal',
              border: OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Save ho raha hai...' : 'Entry save karein'),
          ),
          const SizedBox(height: 8),
          if (_movement == 'out' && _category != 'Other') ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _cropSeasonId,
              decoration: const InputDecoration(
                labelText: 'Kis fasal mein istemal hua?',
                border: OutlineInputBorder(),
              ),
              items: _crops
                  .map(
                    (c) => DropdownMenuItem(
                      value: c.id,
                      child: Text('${c.crop} · ${c.plotName} · ${c.season}'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _cropSeasonId = v),
              validator: (v) => v == null ? 'Fasal select karein' : null,
            ),
            const SizedBox(height: 8),
            const Text(
              'Istemaal ki cost selected fasal ke expenses mein khud add hogi.',
              style: TextStyle(fontSize: 12),
            ),
          ],
          const Text(
            'Stock se zyada istemal ki entry save nahi hogi. Item ka naam aur unit har dafa aik jaisa rakhein.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    ),
  );
}
