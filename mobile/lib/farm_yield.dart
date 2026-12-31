import 'package:flutter/material.dart';
import 'local_store.dart';

class FarmYieldPage extends StatefulWidget {
  const FarmYieldPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<FarmYieldPage> createState() => _FarmYieldPageState();
}

class _FarmYieldPageState extends State<FarmYieldPage> {
  bool _loading = true;
  List<Map<String, Object?>> _summary = [], _records = [];
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final result = await Future.wait([
      PaddyLocalStore.instance.farmYieldSummary(widget.workspaceId),
      PaddyLocalStore.instance.farmYieldRecords(widget.workspaceId),
    ]);
    if (!mounted) return;
    setState(() { _summary = result[0]; _records = result[1]; _loading = false; });
  }
  Future<void> _add() async {
    final crops = await PaddyLocalStore.instance.cropSeasons(widget.workspaceId);
    if (!mounted) return;
    if (crops.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pehle fasal / season add karein.')));
      return;
    }
    final saved = await Navigator.push<bool>(context, MaterialPageRoute(
      builder: (_) => _FarmYieldEntry(workspaceId: widget.workspaceId, crops: crops)));
    if (saved == true) await _load();
  }
  int _int(Object? v) => (v as num?)?.toInt() ?? 0;
  String _qty(Object? v) => ((v as num?) ?? 0).toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Paidawar aur per-acre hisaab')),
    floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.agriculture), label: const Text('Paidawar darj karein')),
    body: _loading ? const Center(child: CircularProgressIndicator()) : RefreshIndicator(
      onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 90), children: [
        const Text('Har katai ka wazan alag darj karein. Per-acre paidawar aur kharcha zameen ke recorded area se calculate hota hai.'),
        const SizedBox(height: 14),
        const Text('Season-wise paidawar aur cost', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        if (_summary.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Abhi koi fasal / season record nahi.'))),
        for (final row in _summary) _summaryCard(row),
        const SizedBox(height: 14),
        const Text('Katai ke records', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        if (_records.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Abhi paidawar record nahi hui.'))),
        for (final row in _records) Card(child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.scale_outlined)),
          title: Text('${_qty(row['quantity'])} ${row['unit']} · ${row['crop']}'),
          subtitle: Text('${row['plot_name']} · ${row['season']} · ${(row['harvested_at'] as String).substring(0, 10)}${(row['quality'] as String).isEmpty ? '' : ' · ${row['quality']}'}${(row['notes'] as String).isEmpty ? '' : '\\n${row['notes']}'}'),
        )),
      ])),
  );
  Widget _summaryCard(Map<String, Object?> row) {
    final area = (row['area'] as num).toDouble();
    final unit = row['area_unit'] as String;
    final totalCost = _int(row['total_cost_paisa']);
    final costPerArea = _int(row['cost_per_area_paisa']);
    final quantity = row['total_yield'] as num?;
    final yieldPerArea = row['yield_per_area'] as num?;
    final yieldUnit = row['unit'] as String?;
    return Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${row['crop']} · ${row['plot_name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
      Text('${row['season']} · ${_qty(area)} $unit'),
      const Divider(),
      _line('Total paidawar', quantity == null ? 'Abhi darj nahi' : '${_qty(quantity)} $yieldUnit'),
      _line('Paidawar per $unit', yieldPerArea == null ? '—' : '${_qty(yieldPerArea)} $yieldUnit / $unit'),
      _line('Kul darj shuda kharcha', 'Rs ${(totalCost / 100).toStringAsFixed(2)}'),
      _line('Kharcha per $unit', 'Rs ${(costPerArea / 100).toStringAsFixed(2)}'),
    ])));
  }
  Widget _line(String label, String value) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(child: Text(label)), const SizedBox(width: 8), Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600)))]));
}

class _FarmYieldEntry extends StatefulWidget {
  const _FarmYieldEntry({required this.workspaceId, required this.crops});
  final String workspaceId;
  final List<CropSeason> crops;
  @override
  State<_FarmYieldEntry> createState() => _FarmYieldEntryState();
}

class _FarmYieldEntryState extends State<_FarmYieldEntry> {
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _quality = TextEditingController();
  final _notes = TextEditingController();
  String? _cropId;
  String _unit = 'Maund';
  DateTime _date = DateTime.now();
  bool _saving = false;
  @override
  void initState() { super.initState(); _cropId = widget.crops.first.id; }
  @override
  void dispose() { _quantity.dispose(); _quality.dispose(); _notes.dispose(); super.dispose(); }
  Future<void> _pickDate() async {
    final picked = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (picked != null && mounted) setState(() => _date = picked);
  }
  Future<void> _save() async {
    if (!_form.currentState!.validate() || _cropId == null) return;
    setState(() => _saving = true);
    try {
      await PaddyLocalStore.instance.addFarmYield(
        id: DateTime.now().microsecondsSinceEpoch.toString(), workspaceId: widget.workspaceId,
        cropSeasonId: _cropId!, quantity: double.parse(_quantity.text.trim()), unit: _unit,
        quality: _quality.text, harvestedAt: _date, notes: _notes.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))));
    } finally { if (mounted) setState(() => _saving = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Katai / paidawar record karein')),
    body: Form(key: _form, child: ListView(padding: const EdgeInsets.all(20), children: [
      DropdownButtonFormField<String>(initialValue: _cropId, decoration: const InputDecoration(labelText: 'Fasal / season', border: OutlineInputBorder()),
        items: widget.crops.map((c) => DropdownMenuItem(value: c.id, child: Text('${c.crop} · ${c.plotName} · ${c.season}'))).toList(),
        onChanged: (v) => setState(() => _cropId = v)),
      const SizedBox(height: 12),
      TextFormField(controller: _quantity, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Paidawar ki quantity', border: OutlineInputBorder()), validator: (v) { final n = double.tryParse(v?.trim() ?? ''); return n == null || !n.isFinite || n <= 0 ? 'Quantity zero se zyada likhein' : null; }),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(initialValue: _unit, decoration: const InputDecoration(labelText: 'Unit', border: OutlineInputBorder()), items: const [DropdownMenuItem(value: 'Maund', child: Text('Maund')), DropdownMenuItem(value: 'Kg', child: Text('Kg')), DropdownMenuItem(value: 'Bora', child: Text('Bora'))], onChanged: (v) { if (v != null) setState(() => _unit = v); }),
      const SizedBox(height: 12),
      Card(child: ListTile(leading: const Icon(Icons.calendar_month), title: const Text('Katai ki tareekh'), subtitle: Text('${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}'), trailing: const Icon(Icons.edit_calendar), onTap: _pickDate)),
      const SizedBox(height: 12),
      TextFormField(controller: _quality, decoration: const InputDecoration(labelText: 'Quality / grade (optional)', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextFormField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes (optional)', border: OutlineInputBorder())),
      const SizedBox(height: 18),
      FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Save ho raha hai...' : 'Paidawar save karein')),
    ])),
  );
}), '');
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Paidawar aur per-acre hisaab')),
    floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.agriculture), label: const Text('Paidawar darj karein')),
    body: _loading ? const Center(child: CircularProgressIndicator()) : RefreshIndicator(
      onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 90), children: [
        const Text('Har katai ka wazan alag darj karein. Per-acre paidawar aur kharcha zameen ke recorded area se calculate hota hai.'),
        const SizedBox(height: 14),
        const Text('Season-wise paidawar aur cost', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        if (_summary.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Abhi koi fasal / season record nahi.'))),
        for (final row in _summary) _summaryCard(row),
        const SizedBox(height: 14),
        const Text('Katai ke records', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        if (_records.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Abhi paidawar record nahi hui.'))),
        for (final row in _records) Card(child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.scale_outlined)),
          title: Text('${_qty(row['quantity'])} ${row['unit']} · ${row['crop']}'),
          subtitle: Text('${row['plot_name']} · ${row['season']} · ${(row['harvested_at'] as String).substring(0, 10)}${(row['quality'] as String).isEmpty ? '' : ' · ${row['quality']}'}${(row['notes'] as String).isEmpty ? '' : '\\n${row['notes']}'}'),
        )),
      ])),
  );
  Widget _summaryCard(Map<String, Object?> row) {
    final area = (row['area'] as num).toDouble();
    final unit = row['area_unit'] as String;
    final totalCost = _int(row['total_cost_paisa']);
    final costPerArea = _int(row['cost_per_area_paisa']);
    final quantity = row['total_yield'] as num?;
    final yieldPerArea = row['yield_per_area'] as num?;
    final yieldUnit = row['unit'] as String?;
    return Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${row['crop']} · ${row['plot_name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
      Text('${row['season']} · ${_qty(area)} $unit'),
      const Divider(),
      _line('Total paidawar', quantity == null ? 'Abhi darj nahi' : '${_qty(quantity)} $yieldUnit'),
      _line('Paidawar per $unit', yieldPerArea == null ? '—' : '${_qty(yieldPerArea)} $yieldUnit / $unit'),
      _line('Kul darj shuda kharcha', 'Rs ${(totalCost / 100).toStringAsFixed(2)}'),
      _line('Kharcha per $unit', 'Rs ${(costPerArea / 100).toStringAsFixed(2)}'),
    ])));
  }
  Widget _line(String label, String value) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(child: Text(label)), const SizedBox(width: 8), Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600)))]));
}

class _FarmYieldEntry extends StatefulWidget {
  const _FarmYieldEntry({required this.workspaceId, required this.crops});
  final String workspaceId;
  final List<CropSeason> crops;
  @override
  State<_FarmYieldEntry> createState() => _FarmYieldEntryState();
}

class _FarmYieldEntryState extends State<_FarmYieldEntry> {
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _quality = TextEditingController();
  final _notes = TextEditingController();
  String? _cropId;
  String _unit = 'Maund';
  DateTime _date = DateTime.now();
  bool _saving = false;
  @override
  void initState() { super.initState(); _cropId = widget.crops.first.id; }
  @override
  void dispose() { _quantity.dispose(); _quality.dispose(); _notes.dispose(); super.dispose(); }
  Future<void> _pickDate() async {
    final picked = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (picked != null && mounted) setState(() => _date = picked);
  }
  Future<void> _save() async {
    if (!_form.currentState!.validate() || _cropId == null) return;
    setState(() => _saving = true);
    try {
      await PaddyLocalStore.instance.addFarmYield(
        id: DateTime.now().microsecondsSinceEpoch.toString(), workspaceId: widget.workspaceId,
        cropSeasonId: _cropId!, quantity: double.parse(_quantity.text.trim()), unit: _unit,
        quality: _quality.text, harvestedAt: _date, notes: _notes.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))));
    } finally { if (mounted) setState(() => _saving = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Katai / paidawar record karein')),
    body: Form(key: _form, child: ListView(padding: const EdgeInsets.all(20), children: [
      DropdownButtonFormField<String>(initialValue: _cropId, decoration: const InputDecoration(labelText: 'Fasal / season', border: OutlineInputBorder()),
        items: widget.crops.map((c) => DropdownMenuItem(value: c.id, child: Text('${c.crop} · ${c.plotName} · ${c.season}'))).toList(),
        onChanged: (v) => setState(() => _cropId = v)),
      const SizedBox(height: 12),
      TextFormField(controller: _quantity, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Paidawar ki quantity', border: OutlineInputBorder()), validator: (v) { final n = double.tryParse(v?.trim() ?? ''); return n == null || !n.isFinite || n <= 0 ? 'Quantity zero se zyada likhein' : null; }),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(initialValue: _unit, decoration: const InputDecoration(labelText: 'Unit', border: OutlineInputBorder()), items: const [DropdownMenuItem(value: 'Maund', child: Text('Maund')), DropdownMenuItem(value: 'Kg', child: Text('Kg')), DropdownMenuItem(value: 'Bora', child: Text('Bora'))], onChanged: (v) { if (v != null) setState(() => _unit = v); }),
      const SizedBox(height: 12),
      Card(child: ListTile(leading: const Icon(Icons.calendar_month), title: const Text('Katai ki tareekh'), subtitle: Text('${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}'), trailing: const Icon(Icons.edit_calendar), onTap: _pickDate)),
      const SizedBox(height: 12),
      TextFormField(controller: _quality, decoration: const InputDecoration(labelText: 'Quality / grade (optional)', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextFormField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes (optional)', border: OutlineInputBorder())),
      const SizedBox(height: 18),
      FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Save ho raha hai...' : 'Paidawar save karein')),
    ])),
  );
}), '');
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Paidawar aur per-acre hisaab')),
    floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.agriculture), label: const Text('Paidawar darj karein')),
    body: _loading ? const Center(child: CircularProgressIndicator()) : RefreshIndicator(
      onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 90), children: [
        const Text('Har katai ka wazan alag darj karein. Per-acre paidawar aur kharcha zameen ke recorded area se calculate hota hai.'),
        const SizedBox(height: 14),
        const Text('Season-wise paidawar aur cost', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        if (_summary.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Abhi koi fasal / season record nahi.'))),
        for (final row in _summary) _summaryCard(row),
        const SizedBox(height: 14),
        const Text('Katai ke records', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        if (_records.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Abhi paidawar record nahi hui.'))),
        for (final row in _records) Card(child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.scale_outlined)),
          title: Text('${_qty(row['quantity'])} ${row['unit']} · ${row['crop']}'),
          subtitle: Text('${row['plot_name']} · ${row['season']} · ${(row['harvested_at'] as String).substring(0, 10)}${(row['quality'] as String).isEmpty ? '' : ' · ${row['quality']}'}${(row['notes'] as String).isEmpty ? '' : '\\n${row['notes']}'}'),
        )),
      ])),
  );
  Widget _summaryCard(Map<String, Object?> row) {
    final area = (row['area'] as num).toDouble();
    final unit = row['area_unit'] as String;
    final totalCost = _int(row['total_cost_paisa']);
    final costPerArea = _int(row['cost_per_area_paisa']);
    final quantity = row['total_yield'] as num?;
    final yieldPerArea = row['yield_per_area'] as num?;
    final yieldUnit = row['unit'] as String?;
    return Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${row['crop']} · ${row['plot_name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
      Text('${row['season']} · ${_qty(area)} $unit'),
      const Divider(),
      _line('Total paidawar', quantity == null ? 'Abhi darj nahi' : '${_qty(quantity)} $yieldUnit'),
      _line('Paidawar per $unit', yieldPerArea == null ? '—' : '${_qty(yieldPerArea)} $yieldUnit / $unit'),
      _line('Kul darj shuda kharcha', 'Rs ${(totalCost / 100).toStringAsFixed(2)}'),
      _line('Kharcha per $unit', 'Rs ${(costPerArea / 100).toStringAsFixed(2)}'),
    ])));
  }
  Widget _line(String label, String value) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(child: Text(label)), const SizedBox(width: 8), Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600)))]));
}

class _FarmYieldEntry extends StatefulWidget {
  const _FarmYieldEntry({required this.workspaceId, required this.crops});
  final String workspaceId;
  final List<CropSeason> crops;
  @override
  State<_FarmYieldEntry> createState() => _FarmYieldEntryState();
}

class _FarmYieldEntryState extends State<_FarmYieldEntry> {
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _quality = TextEditingController();
  final _notes = TextEditingController();
  String? _cropId;
  String _unit = 'Maund';
  DateTime _date = DateTime.now();
  bool _saving = false;
  @override
  void initState() { super.initState(); _cropId = widget.crops.first.id; }
  @override
  void dispose() { _quantity.dispose(); _quality.dispose(); _notes.dispose(); super.dispose(); }
  Future<void> _pickDate() async {
    final picked = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (picked != null && mounted) setState(() => _date = picked);
  }
  Future<void> _save() async {
    if (!_form.currentState!.validate() || _cropId == null) return;
    setState(() => _saving = true);
    try {
      await PaddyLocalStore.instance.addFarmYield(
        id: DateTime.now().microsecondsSinceEpoch.toString(), workspaceId: widget.workspaceId,
        cropSeasonId: _cropId!, quantity: double.parse(_quantity.text.trim()), unit: _unit,
        quality: _quality.text, harvestedAt: _date, notes: _notes.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))));
    } finally { if (mounted) setState(() => _saving = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Katai / paidawar record karein')),
    body: Form(key: _form, child: ListView(padding: const EdgeInsets.all(20), children: [
      DropdownButtonFormField<String>(initialValue: _cropId, decoration: const InputDecoration(labelText: 'Fasal / season', border: OutlineInputBorder()),
        items: widget.crops.map((c) => DropdownMenuItem(value: c.id, child: Text('${c.crop} · ${c.plotName} · ${c.season}'))).toList(),
        onChanged: (v) => setState(() => _cropId = v)),
      const SizedBox(height: 12),
      TextFormField(controller: _quantity, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Paidawar ki quantity', border: OutlineInputBorder()), validator: (v) { final n = double.tryParse(v?.trim() ?? ''); return n == null || !n.isFinite || n <= 0 ? 'Quantity zero se zyada likhein' : null; }),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(initialValue: _unit, decoration: const InputDecoration(labelText: 'Unit', border: OutlineInputBorder()), items: const [DropdownMenuItem(value: 'Maund', child: Text('Maund')), DropdownMenuItem(value: 'Kg', child: Text('Kg')), DropdownMenuItem(value: 'Bora', child: Text('Bora'))], onChanged: (v) { if (v != null) setState(() => _unit = v); }),
      const SizedBox(height: 12),
      Card(child: ListTile(leading: const Icon(Icons.calendar_month), title: const Text('Katai ki tareekh'), subtitle: Text('${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}'), trailing: const Icon(Icons.edit_calendar), onTap: _pickDate)),
      const SizedBox(height: 12),
      TextFormField(controller: _quality, decoration: const InputDecoration(labelText: 'Quality / grade (optional)', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextFormField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes (optional)', border: OutlineInputBorder())),
      const SizedBox(height: 18),
      FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Save ho raha hai...' : 'Paidawar save karein')),
    ])),
  );
}), '');
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Paidawar aur per-acre hisaab')),
    floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.agriculture), label: const Text('Paidawar darj karein')),
    body: _loading ? const Center(child: CircularProgressIndicator()) : RefreshIndicator(
      onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 90), children: [
        const Text('Har katai ka wazan alag darj karein. Per-acre paidawar aur kharcha zameen ke recorded area se calculate hota hai.'),
        const SizedBox(height: 14),
        const Text('Season-wise paidawar aur cost', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        if (_summary.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Abhi koi fasal / season record nahi.'))),
        for (final row in _summary) _summaryCard(row),
        const SizedBox(height: 14),
        const Text('Katai ke records', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        if (_records.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Abhi paidawar record nahi hui.'))),
        for (final row in _records) Card(child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.scale_outlined)),
          title: Text('${_qty(row['quantity'])} ${row['unit']} · ${row['crop']}'),
          subtitle: Text('${row['plot_name']} · ${row['season']} · ${(row['harvested_at'] as String).substring(0, 10)}${(row['quality'] as String).isEmpty ? '' : ' · ${row['quality']}'}${(row['notes'] as String).isEmpty ? '' : '\\n${row['notes']}'}'),
        )),
      ])),
  );
  Widget _summaryCard(Map<String, Object?> row) {
    final area = (row['area'] as num).toDouble();
    final unit = row['area_unit'] as String;
    final totalCost = _int(row['total_cost_paisa']);
    final costPerArea = _int(row['cost_per_area_paisa']);
    final quantity = row['total_yield'] as num?;
    final yieldPerArea = row['yield_per_area'] as num?;
    final yieldUnit = row['unit'] as String?;
    return Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${row['crop']} · ${row['plot_name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
      Text('${row['season']} · ${_qty(area)} $unit'),
      const Divider(),
      _line('Total paidawar', quantity == null ? 'Abhi darj nahi' : '${_qty(quantity)} $yieldUnit'),
      _line('Paidawar per $unit', yieldPerArea == null ? '—' : '${_qty(yieldPerArea)} $yieldUnit / $unit'),
      _line('Kul darj shuda kharcha', 'Rs ${(totalCost / 100).toStringAsFixed(2)}'),
      _line('Kharcha per $unit', 'Rs ${(costPerArea / 100).toStringAsFixed(2)}'),
    ])));
  }
  Widget _line(String label, String value) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(child: Text(label)), const SizedBox(width: 8), Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600)))]));
}

class _FarmYieldEntry extends StatefulWidget {
  const _FarmYieldEntry({required this.workspaceId, required this.crops});
  final String workspaceId;
  final List<CropSeason> crops;
  @override
  State<_FarmYieldEntry> createState() => _FarmYieldEntryState();
}

class _FarmYieldEntryState extends State<_FarmYieldEntry> {
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _quality = TextEditingController();
  final _notes = TextEditingController();
  String? _cropId;
  String _unit = 'Maund';
  DateTime _date = DateTime.now();
  bool _saving = false;
  @override
  void initState() { super.initState(); _cropId = widget.crops.first.id; }
  @override
  void dispose() { _quantity.dispose(); _quality.dispose(); _notes.dispose(); super.dispose(); }
  Future<void> _pickDate() async {
    final picked = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (picked != null && mounted) setState(() => _date = picked);
  }
  Future<void> _save() async {
    if (!_form.currentState!.validate() || _cropId == null) return;
    setState(() => _saving = true);
    try {
      await PaddyLocalStore.instance.addFarmYield(
        id: DateTime.now().microsecondsSinceEpoch.toString(), workspaceId: widget.workspaceId,
        cropSeasonId: _cropId!, quantity: double.parse(_quantity.text.trim()), unit: _unit,
        quality: _quality.text, harvestedAt: _date, notes: _notes.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))));
    } finally { if (mounted) setState(() => _saving = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Katai / paidawar record karein')),
    body: Form(key: _form, child: ListView(padding: const EdgeInsets.all(20), children: [
      DropdownButtonFormField<String>(initialValue: _cropId, decoration: const InputDecoration(labelText: 'Fasal / season', border: OutlineInputBorder()),
        items: widget.crops.map((c) => DropdownMenuItem(value: c.id, child: Text('${c.crop} · ${c.plotName} · ${c.season}'))).toList(),
        onChanged: (v) => setState(() => _cropId = v)),
      const SizedBox(height: 12),
      TextFormField(controller: _quantity, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Paidawar ki quantity', border: OutlineInputBorder()), validator: (v) { final n = double.tryParse(v?.trim() ?? ''); return n == null || !n.isFinite || n <= 0 ? 'Quantity zero se zyada likhein' : null; }),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(initialValue: _unit, decoration: const InputDecoration(labelText: 'Unit', border: OutlineInputBorder()), items: const [DropdownMenuItem(value: 'Maund', child: Text('Maund')), DropdownMenuItem(value: 'Kg', child: Text('Kg')), DropdownMenuItem(value: 'Bora', child: Text('Bora'))], onChanged: (v) { if (v != null) setState(() => _unit = v); }),
      const SizedBox(height: 12),
      Card(child: ListTile(leading: const Icon(Icons.calendar_month), title: const Text('Katai ki tareekh'), subtitle: Text('${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}'), trailing: const Icon(Icons.edit_calendar), onTap: _pickDate)),
      const SizedBox(height: 12),
      TextFormField(controller: _quality, decoration: const InputDecoration(labelText: 'Quality / grade (optional)', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextFormField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes (optional)', border: OutlineInputBorder())),
      const SizedBox(height: 18),
      FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Save ho raha hai...' : 'Paidawar save karein')),
    ])),
  );
}