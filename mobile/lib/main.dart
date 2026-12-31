import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'auth_flow.dart';
import 'local_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PaddyApp());
}

class PaddyApp extends StatelessWidget {
  const PaddyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Paddy App — Digital Munshi',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF246B45)),
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFFF7F8F5),
    ),
    home: AuthGate(
      homeBuilder: (context, logout, workspaces) =>
          WorkspacePage(onLogout: logout, workspaces: workspaces),
    ),
  );
}

class WorkspacePage extends StatelessWidget {
  const WorkspacePage({this.onLogout, this.workspaces = const [], super.key});
  final Future<void> Function()? onLogout;
  final List<Map<String, dynamic>> workspaces;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Paddy App'),
      actions: [
        if (onLogout != null)
          IconButton(onPressed: onLogout, icon: const Icon(Icons.logout)),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Digital Munshi',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('Apna kharid, farokht aur khet ka hisaab aik jagah rakhein.'),
        const SizedBox(height: 24),
        if (workspaces.isEmpty && onLogout == null) ...[
          _WorkspaceCard(
            title: 'Tijarat / Trader',
            subtitle: 'Kharid, farokht, stock aur hisaab',
            icon: Icons.storefront,
            onTap: () => _open(context, 'Trader', 'preview-trader'),
          ),
          _WorkspaceCard(
            title: 'Zaraat / Farmer',
            subtitle: 'Zameen, fasal, pani aur kharcha',
            icon: Icons.agriculture,
            onTap: () => _open(context, 'Farmer', 'preview-farmer'),
          ),
        ] else if (workspaces.isEmpty)
          const Text(
            'Is account ke liye koi active workspace nahi mila.',
            textAlign: TextAlign.center,
          )
        else
          for (final w in workspaces)
            _WorkspaceCard(
              title: w['name'] as String? ?? 'Workspace',
              subtitle: (w['workspace_type'] as String? ?? 'mixed') +
                  ' · ' + (w['role'] as String? ?? 'member'),
              icon: w['workspace_type'] == 'trader'
                  ? Icons.storefront
                  : Icons.agriculture,
              onTap: () => _open(
                context,
                switch (w['workspace_type']) {
                  'trader' => 'Trader',
                  'farmer' => 'Farmer',
                  _ => 'Mixed',
                },
                w['id'] as String? ?? '',
                w['name'] as String?,
              ),
            ),
        const SizedBox(height: 24),
        const Text(
          'Offline mode: entries phone par save hoti hain. Cloud sync baad mein connect hoga.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.black54, fontSize: 13),
        ),
      ],
    ),
  );

  void _open(BuildContext context, String type, String id, [String? name]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MunshiHome(
          workspace: type,
          workspaceId: id,
          workspaceName: name,
        ),
      ),
    );
  }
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
    child: ListTile(
      contentPadding: const EdgeInsets.all(18),
      leading: Icon(icon, size: 38),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

class MunshiHome extends StatefulWidget {
  const MunshiHome({
    super.key,
    required this.workspace,
    required this.workspaceId,
    this.workspaceName,
  });
  final String workspace;
  final String workspaceId;
  final String? workspaceName;
  @override
  State<MunshiHome> createState() => _MunshiHomeState();
}

class _MunshiHomeState extends State<MunshiHome> {
  List<PaddyPurchase> _entries = [];
  double _total = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = PaddyLocalStore.instance;
    final entries = await store.purchasesForWorkspace(widget.workspaceId);
    final total = await store.totalPurchases(widget.workspaceId);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _total = total;
      _loading = false;
    });
  }

  Future<void> _addPurchase() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PurchaseEntryPage(workspaceId: widget.workspaceId),
      ),
    );
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final trader = widget.workspace != 'Farmer';
    return Scaffold(
      appBar: AppBar(title: Text(widget.workspaceName ?? widget.workspace)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Text('Aaj ka hisaab',
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: _MetricCard(
                  label: 'Kharid ka total',
                  value: _loading ? '...' : 'Rs ' + _total.toStringAsFixed(0),
                  icon: Icons.shopping_bag_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  label: 'Kharid entries',
                  value: _loading ? '...' : _entries.length.toString(),
                  icon: Icons.receipt_long,
                ),
              ),
            ]),
            const SizedBox(height: 20),
            if (trader) ...[
              FilledButton.icon(
                onPressed: _addPurchase,
                icon: const Icon(Icons.add),
                label: const Padding(
                  padding: EdgeInsets.all(13),
                  child: Text('Nayi paddy kharid'),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Recent kharid',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PurchaseHistoryPage(
                          workspaceId: widget.workspaceId,
                        ),
                      ),
                    ),
                    child: const Text('Tamam dekhein'),
                  ),
                ],
              ),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_entries.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(22),
                    child: Text(
                      'Abhi koi kharid record nahi hui. Pehli entry banayein.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                for (final entry in _entries.take(10))
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.grass)),
                      title: Text(entry.supplier),
                      subtitle: Text(
                        entry.variety + ' · ' +
                        entry.quantity.toString() + ' ' + entry.unit +
                        ' · Rs ' + entry.rate.toStringAsFixed(0) +
                        ' per ' + entry.unit,
                      ),
                      isThreeLine: true,
                      trailing: Text(
                        'Rs ' + entry.total.toStringAsFixed(0),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
            ] else
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(22),
                  child: Text(
                    'Farmer diary: khet, fasal, aabpashi aur kharchay ka module aglay marhalay mein add hoga.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            const Text(
              'Device par offline save ho raha hai',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class PurchaseHistoryPage extends StatefulWidget {
  const PurchaseHistoryPage({super.key, required this.workspaceId});
  final String workspaceId;

  @override
  State<PurchaseHistoryPage> createState() => _PurchaseHistoryPageState();
}

class _PurchaseHistoryPageState extends State<PurchaseHistoryPage> {
  late Future<List<PaddyPurchase>> _entries;

  @override
  void initState() {
    super.initState();
    _entries = PaddyLocalStore.instance.purchasesForWorkspace(widget.workspaceId);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kharid ka mukammal record')),
    body: FutureBuilder<List<PaddyPurchase>>(
      future: _entries,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Kharid record load nahi ho saka.'));
        }
        final entries = snapshot.data ?? const <PaddyPurchase>[];
        if (entries.isEmpty) {
          return const Center(child: Text('Abhi koi kharid record nahi hui.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            final date = entry.createdAt.toLocal();
            final dateLabel = date.day.toString().padLeft(2, '0') + '/' +
                date.month.toString().padLeft(2, '0') + '/' + date.year.toString();
            return Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.grass)),
                title: Text(entry.supplier),
                subtitle: Text(
                  entry.variety + ' · ' + entry.quantity.toString() + ' ' +
                  entry.unit + '\n' + dateLabel,
                ),
                isThreeLine: true,
                trailing: Text(
                  'Rs ' + entry.total.toStringAsFixed(2),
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

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final String value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon),
          const SizedBox(height: 10),
          Text(label, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 5),
          Text(value,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        ],
      ),
    ),
  );
}

class PurchaseEntryPage extends StatefulWidget {
  const PurchaseEntryPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<PurchaseEntryPage> createState() => _PurchaseEntryPageState();
}

class _PurchaseEntryPageState extends State<PurchaseEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _supplier = TextEditingController();
  final _variety = TextEditingController();
  final _quantity = TextEditingController();
  final _rate = TextEditingController();
  String _unit = 'Maund';
  bool _saving = false;
  String? _error;

  double? get _calculatedTotal {
    final q = double.tryParse(_quantity.text.trim());
    final r = double.tryParse(_rate.text.trim());
    if (q == null || r == null || !q.isFinite || !r.isFinite || q <= 0 || r < 0) {
      return null;
    }
    return (q * r * 100).round() / 100;
  }

  @override
  void dispose() {
    _supplier.dispose();
    _variety.dispose();
    _quantity.dispose();
    _rate.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Yeh maloomat zaroori hai' : null;

  String? _positive(String? value) {
    final n = double.tryParse(value?.trim() ?? '');
    return n == null || !n.isFinite || n <= 0
        ? 'Zero se bara sahi number likhein'
        : null;
  }

  String? _nonNegative(String? value) {
    final n = double.tryParse(value?.trim() ?? '');
    return n == null || !n.isFinite || n < 0 ? 'Sahi rate likhein' : null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final quantity = double.parse(_quantity.text.trim());
    final rate = double.parse(_rate.text.trim());
    final total = (quantity * rate * 100).round() / 100;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kharid ki tasdeeq'),
        content: Text(
          'Supplier: ' + _supplier.text.trim() + '\n' +
          'Variety: ' + _variety.text.trim() + '\n' +
          'Wazan: ' + quantity.toString() + ' ' + _unit + '\n' +
          'Rate: Rs ' + rate.toStringAsFixed(2) + ' per ' + _unit + '\n' +
          'Kul raqam: Rs ' + total.toStringAsFixed(2) +
          '\n\nKya yeh tafseel durust hai?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Wapas jao'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save karein'),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final id = DateTime.now().microsecondsSinceEpoch.toString() +
          '-' + Random.secure().nextInt(1 << 32).toString();
      await PaddyLocalStore.instance.addPurchase(
        id: id,
        workspaceId: widget.workspaceId,
        supplier: _supplier.text,
        variety: _variety.text,
        quantity: quantity,
        unit: _unit,
        rate: rate,
        total: total,
        createdAt: DateTime.now(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = 'Record save nahi hua: ' + e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nayi paddy kharid')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Kharid ki tafseel',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 18),
          TextFormField(
            controller: _supplier,
            decoration: const InputDecoration(
              labelText: 'Supplier / Bechnay walay ka naam',
              border: OutlineInputBorder(),
            ),
            validator: _required,
            textCapitalization: TextCapitalization.words,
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
            onChanged: (v) { if (v != null) setState(() => _unit = v); },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _quantity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Quantity (' + _unit + ')',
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
              labelText: 'Rate (Rs per ' + _unit + ')',
              border: const OutlineInputBorder(),
            ),
            validator: _nonNegative,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Kul raqam'),
                  const SizedBox(height: 6),
                  Text(
                    _calculatedTotal == null
                        ? 'Quantity aur rate likhein'
                        : 'Rs ' + _calculatedTotal!.toStringAsFixed(2),
                    key: const ValueKey('purchase-total'),
                    style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Hisab: quantity × rate. Unit conversion aglay marhalay mein add hogi.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save),
            label: Padding(
              padding: const EdgeInsets.all(13),
              child: Text(_saving ? 'Save ho raha hai...' : 'Kharid save karein'),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Entry pehle is device par save hogi. Internet ke baghair bhi record mehfooz rahega.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, fontSize: 13),
          ),
        ],
      ),
    ),
  );
}
