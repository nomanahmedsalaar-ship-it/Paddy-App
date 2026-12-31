import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'auth_flow.dart';
import 'local_store.dart';
import 'farm_activity.dart';
import 'farm_sales.dart';
import 'farm_inventory.dart';
import 'farm_tasks.dart';
import 'farm_yield.dart';
import 'voice_input.dart';
import 'entry_draft_chat.dart';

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
        const Text(
          'Digital Munshi',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Apna kharid, farokht aur khet ka hisaab aik jagah rakhein.',
        ),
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
              subtitle:
                  (w['workspace_type'] as String? ?? 'mixed') +
                  ' · ' +
                  (w['role'] as String? ?? 'member'),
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
        builder: (_) => type == 'Farmer'
            ? FarmerDashboardPage(workspaceId: id, workspaceName: name)
            : MunshiHome(workspace: type, workspaceId: id, workspaceName: name),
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

String _newLocalId() =>
    DateTime.now().microsecondsSinceEpoch.toString() +
    '-' +
    Random.secure().nextInt(1 << 32).toString();

class FarmerDashboardPage extends StatefulWidget {
  const FarmerDashboardPage({
    super.key,
    required this.workspaceId,
    this.workspaceName,
  });
  final String workspaceId;
  final String? workspaceName;
  @override
  State<FarmerDashboardPage> createState() => _FarmerDashboardPageState();
}

class _FarmerDashboardPageState extends State<FarmerDashboardPage> {
  List<FarmPlot> _plots = [];
  List<CropSeason> _crops = [];
  List<FarmExpense> _expenses = [];
  double _expenseTotal = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = PaddyLocalStore.instance;
    final results = await Future.wait([
      store.farmPlots(widget.workspaceId),
      store.cropSeasons(widget.workspaceId),
      store.farmExpenses(widget.workspaceId),
      store.totalFarmExpenses(widget.workspaceId),
    ]);
    if (!mounted) return;
    setState(() {
      _plots = results[0] as List<FarmPlot>;
      _crops = results[1] as List<CropSeason>;
      _expenses = results[2] as List<FarmExpense>;
      _expenseTotal = results[3] as double;
      _loading = false;
    });
  }

  Future<void> _openEntry(Widget page) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    if (saved == true) await _load();
  }

  Future<void> _updateCrop(CropSeason crop) async {
    final status = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Fasal ki halat update karein'),
              subtitle: Text(crop.crop + ' · ' + crop.plotName),
            ),
            ListTile(
              leading: const Icon(Icons.grass),
              title: const Text('Fasal abhi chal rahi hai'),
              onTap: () => Navigator.pop(ctx, 'active'),
            ),
            ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: const Text('Katai mukammal ho gayi'),
              onTap: () => Navigator.pop(ctx, 'harvested'),
            ),
          ],
        ),
      ),
    );
    if (status == null) return;
    await PaddyLocalStore.instance.updateCropStatus(
      workspaceId: widget.workspaceId,
      cropSeasonId: crop.id,
      status: status,
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.workspaceName ?? 'Farmer diary')),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text(
            'Mera khet — rozana hisaab',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text('Zameen, fasal aur har kharchay ka record aik jagah.'),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'Mere khet',
                  value: _loading ? '...' : _plots.length.toString(),
                  icon: Icons.landscape_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  label: 'Fasalain',
                  value: _loading
                      ? '...'
                      : _crops
                            .where((c) => c.status != 'harvested')
                            .length
                            .toString(),
                  icon: Icons.grass,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _MetricCard(
            label: 'Kul farming kharcha',
            value: _loading ? '...' : 'Rs ' + _expenseTotal.toStringAsFixed(0),
            icon: Icons.account_balance_wallet_outlined,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () =>
                _openEntry(PlotEntryPage(workspaceId: widget.workspaceId)),
            icon: const Icon(Icons.add_home_work_outlined),
            label: const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Naya khet / zameen add karein'),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _plots.isEmpty
                ? null
                : () => _openEntry(
                    CropEntryPage(workspaceId: widget.workspaceId),
                  ),
            icon: const Icon(Icons.grass),
            label: const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Nayi fasal / season shuru karein'),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _plots.isEmpty
                ? null
                : () => _openEntry(
                    FarmExpenseEntryPage(workspaceId: widget.workspaceId),
                  ),
            icon: const Icon(Icons.receipt_long),
            label: const Text('Farming kharcha likhein'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _crops.isEmpty
                ? null
                : () => _openEntry(
                    FarmActivityPage(workspaceId: widget.workspaceId),
                  ),
            icon: const Icon(Icons.water_drop_outlined),
            label: const Text('Aabpashi, khaad/spray aur katai record karein'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () =>
                _openEntry(FarmTasksPage(workspaceId: widget.workspaceId)),
            icon: const Icon(Icons.event_note_outlined),
            label: const Text('Fasal schedule aur reminders'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () =>
                _openEntry(FarmInventoryPage(workspaceId: widget.workspaceId)),
            icon: const Icon(Icons.inventory_2_outlined),
            label: const Text('Beej, khaad aur spray ka stock manage karein'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _crops.isEmpty
                ? null
                : () => _openEntry(
                    FarmYieldPage(workspaceId: widget.workspaceId),
                  ),
            icon: const Icon(Icons.scale_outlined),
            label: const Text('Paidawar aur per-acre hisaab'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _crops.isEmpty
                ? null
                : () => _openEntry(
                    FarmSalesPage(workspaceId: widget.workspaceId),
                  ),
            icon: const Icon(Icons.point_of_sale),
            label: const Text('Fasal ki sale aur season munafa dekhein'),
          ),
          const SizedBox(height: 20),
          const Text(
            'Meri zameen',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_plots.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text('Pehle apne khet ka naam aur area add karein.'),
              ),
            )
          else
            for (final plot in _plots)
              Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.landscape)),
                  title: Text(plot.name),
                  subtitle: Text(
                    plot.area.toString() +
                        ' ' +
                        plot.areaUnit +
                        (plot.location.isEmpty ? '' : ' · ' + plot.location),
                  ),
                ),
              ),
          const SizedBox(height: 14),
          const Text(
            'Fasal aur season',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          if (!_loading && _crops.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  'Abhi koi fasal darj nahi. Apne khet par naya season shuru karein.',
                ),
              ),
            ),
          for (final crop in _crops)
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.agriculture)),
                title: Text(
                  crop.crop +
                      (crop.variety.isEmpty ? '' : ' · ' + crop.variety),
                ),
                subtitle: Text(
                  crop.plotName +
                      ' · ' +
                      crop.season +
                      ' · ' +
                      crop.sowingDate.toLocal().toString().split(' ').first +
                      ' · ' +
                      (crop.status == 'harvested'
                          ? 'Katai mukammal'
                          : 'Fasal jari'),
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (_) => _updateCrop(crop),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'update',
                      child: Text('Status update'),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          const Text(
            'Recent kharchay',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          if (!_loading && _expenses.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text('Abhi farming expense record nahi hua.'),
              ),
            ),
          for (final expense in _expenses.take(8))
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.payments_outlined),
                ),
                title: Text(expense.category),
                subtitle: Text(
                  expense.description.isEmpty
                      ? expense.expenseDate
                            .toLocal()
                            .toString()
                            .split(' ')
                            .first
                      : expense.description +
                            ' · ' +
                            expense.expenseDate
                                .toLocal()
                                .toString()
                                .split(' ')
                                .first,
                ),
                trailing: Text(
                  'Rs ' + expense.amount.toStringAsFixed(0),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class PlotEntryPage extends StatefulWidget {
  const PlotEntryPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<PlotEntryPage> createState() => _PlotEntryPageState();
}

class _PlotEntryPageState extends State<PlotEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _area = TextEditingController();
  final _location = TextEditingController();
  String _unit = 'Acre';
  bool _saving = false;
  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    _location.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Naya khet add karein')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Khet ka naam / number',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Khet ka naam likhein' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _area,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Zameen ka area',
              border: OutlineInputBorder(),
            ),
            validator: (v) {
              final n = double.tryParse(v?.trim() ?? '');
              return n == null || !n.isFinite || n <= 0
                  ? 'Sahi area likhein'
                  : null;
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _unit,
            decoration: const InputDecoration(
              labelText: 'Area unit',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'Acre', child: Text('Acre')),
              DropdownMenuItem(value: 'Hectare', child: Text('Hectare')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _unit = v);
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _location,
            decoration: const InputDecoration(
              labelText: 'Gaon / ilaqa (optional)',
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
                      await PaddyLocalStore.instance.addFarmPlot(
                        id: _newLocalId(),
                        workspaceId: widget.workspaceId,
                        name: _name.text,
                        area: double.parse(_area.text.trim()),
                        areaUnit: _unit,
                        location: _location.text,
                        createdAt: DateTime.now(),
                      );
                      if (mounted) Navigator.pop(context, true);
                    } catch (e) {
                      if (mounted)
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(e.toString())));
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
            child: Text(_saving ? 'Save ho raha hai...' : 'Khet save karein'),
          ),
        ],
      ),
    ),
  );
}

class CropEntryPage extends StatefulWidget {
  const CropEntryPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<CropEntryPage> createState() => _CropEntryPageState();
}

class _CropEntryPageState extends State<CropEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _crop = TextEditingController();
  final _variety = TextEditingController();
  final _notes = TextEditingController();
  late Future<List<FarmPlot>> _plots;
  String? _plotId;
  String _season = 'Kharif';
  DateTime _sowingDate = DateTime.now();
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    _plots = PaddyLocalStore.instance.farmPlots(widget.workspaceId);
  }

  @override
  void dispose() {
    _crop.dispose();
    _variety.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nayi fasal / season')),
    body: FutureBuilder<List<FarmPlot>>(
      future: _plots,
      builder: (context, snapshot) {
        final plots = snapshot.data ?? const <FarmPlot>[];
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (plots.isEmpty)
          return const Center(child: Text('Pehle khet add karein.'));
        _plotId ??= plots.first.id;
        return Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              DropdownButtonFormField<String>(
                initialValue: _plotId,
                decoration: const InputDecoration(
                  labelText: 'Khet',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final plot in plots)
                    DropdownMenuItem(value: plot.id, child: Text(plot.name)),
                ],
                onChanged: (v) => setState(() => _plotId = v),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _crop,
                decoration: const InputDecoration(
                  labelText: 'Fasal ka naam (misal: Paddy)',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Fasal ka naam zaroori hai'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _variety,
                decoration: const InputDecoration(
                  labelText: 'Variety (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _season,
                decoration: const InputDecoration(
                  labelText: 'Season',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Kharif', child: Text('Kharif')),
                  DropdownMenuItem(value: 'Rabi', child: Text('Rabi')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _season = v);
                },
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _sowingDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (date != null) setState(() => _sowingDate = date);
                },
                icon: const Icon(Icons.calendar_month),
                label: Text(
                  'Beejai ki tareekh: ' +
                      _sowingDate.toLocal().toString().split(' ').first,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _notes,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving
                    ? null
                    : () async {
                        if (!_formKey.currentState!.validate() ||
                            _plotId == null)
                          return;
                        setState(() => _saving = true);
                        try {
                          await PaddyLocalStore.instance.addCropSeason(
                            id: _newLocalId(),
                            workspaceId: widget.workspaceId,
                            plotId: _plotId!,
                            crop: _crop.text,
                            variety: _variety.text,
                            season: _season,
                            sowingDate: _sowingDate,
                            notes: _notes.text,
                          );
                          if (mounted) Navigator.pop(context, true);
                        } catch (e) {
                          if (mounted)
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString())),
                            );
                        } finally {
                          if (mounted) setState(() => _saving = false);
                        }
                      },
                child: Text(
                  _saving ? 'Save ho raha hai...' : 'Fasal save karein',
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class FarmExpenseEntryPage extends StatefulWidget {
  const FarmExpenseEntryPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<FarmExpenseEntryPage> createState() => _FarmExpenseEntryPageState();
}

class _FarmExpenseEntryPageState extends State<FarmExpenseEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  late Future<List<FarmPlot>> _plots;
  List<CropSeason> _crops = [];
  String? _plotId;
  String? _cropId;
  String _category = 'Beej';
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    _plots = PaddyLocalStore.instance.farmPlots(widget.workspaceId);
    _loadCrops();
  }

  Future<void> _loadCrops() async {
    final crops = await PaddyLocalStore.instance.cropSeasons(
      widget.workspaceId,
    );
    if (mounted) setState(() => _crops = crops);
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Farming kharcha')),
    body: FutureBuilder<List<FarmPlot>>(
      future: _plots,
      builder: (context, snapshot) {
        final plots = snapshot.data ?? const <FarmPlot>[];
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (plots.isEmpty)
          return const Center(child: Text('Pehle khet add karein.'));
        _plotId ??= plots.first.id;
        final crops = _crops.where((crop) => crop.plotId == _plotId).toList();
        if (_cropId != null && !crops.any((crop) => crop.id == _cropId))
          _cropId = null;
        return Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              DropdownButtonFormField<String>(
                initialValue: _plotId,
                decoration: const InputDecoration(
                  labelText: 'Khet',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final plot in plots)
                    DropdownMenuItem(value: plot.id, child: Text(plot.name)),
                ],
                onChanged: (v) => setState(() {
                  _plotId = v;
                  _cropId = null;
                }),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _cropId,
                decoration: const InputDecoration(
                  labelText: 'Fasal (optional)',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text('Kisi khaas fasal se link nahi'),
                  ),
                  for (final crop in crops)
                    DropdownMenuItem(
                      value: crop.id,
                      child: Text(crop.crop + ' · ' + crop.season),
                    ),
                ],
                onChanged: (v) => setState(() => _cropId = v),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Kharchay ki qisam',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Beej', child: Text('Beej')),
                  DropdownMenuItem(value: 'Khaad', child: Text('Khaad')),
                  DropdownMenuItem(
                    value: 'Spray / Dawa',
                    child: Text('Spray / Dawa'),
                  ),
                  DropdownMenuItem(
                    value: 'Pani / Diesel',
                    child: Text('Pani / Diesel'),
                  ),
                  DropdownMenuItem(value: 'Mazdoori', child: Text('Mazdoori')),
                  DropdownMenuItem(
                    value: 'Tractor / Machinery',
                    child: Text('Tractor / Machinery'),
                  ),
                  DropdownMenuItem(
                    value: 'Transport',
                    child: Text('Transport'),
                  ),
                  DropdownMenuItem(value: 'Other', child: Text('Other')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Raqam (Rs)',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final n = double.tryParse(v?.trim() ?? '');
                  return n == null || !n.isFinite || n <= 0
                      ? 'Sahi raqam likhein'
                      : null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _description,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Tafseel (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving
                    ? null
                    : () async {
                        if (!_formKey.currentState!.validate() ||
                            _plotId == null)
                          return;
                        setState(() => _saving = true);
                        try {
                          await PaddyLocalStore.instance.addFarmExpense(
                            id: _newLocalId(),
                            workspaceId: widget.workspaceId,
                            plotId: _plotId!,
                            cropSeasonId: _cropId,
                            category: _category,
                            description: _description.text,
                            amount: double.parse(_amount.text.trim()),
                            expenseDate: DateTime.now(),
                          );
                          if (mounted) Navigator.pop(context, true);
                        } catch (e) {
                          if (mounted)
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString())),
                            );
                        } finally {
                          if (mounted) setState(() => _saving = false);
                        }
                      },
                child: Text(
                  _saving ? 'Save ho raha hai...' : 'Kharcha save karein',
                ),
              ),
            ],
          ),
        );
      },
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
  double _salesTotal = 0;
  double _receivables = 0;
  List<PaddyStock> _stock = [];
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
    final sales = await store.totalSales(widget.workspaceId);
    final receivables = await store.totalReceivables(widget.workspaceId);
    final stock = await store.stockForWorkspace(widget.workspaceId);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _total = total;
      _salesTotal = sales;
      _receivables = receivables;
      _stock = stock;
      _loading = false;
    });
  }

  Future<void> _addSale() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SaleEntryPage(workspaceId: widget.workspaceId),
      ),
    );
    if (saved == true) await _load();
  }

  void _openStock() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StockPage(workspaceId: widget.workspaceId),
      ),
    );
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
            const Text(
              'Aaj ka hisaab',
              style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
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
              ],
            ),
            const SizedBox(height: 20),
            if (trader) ...[
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'Farokht',
                      value: _loading
                          ? '...'
                          : 'Rs ' + _salesTotal.toStringAsFixed(0),
                      icon: Icons.point_of_sale,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      label: 'Customer udhaar',
                      value: _loading
                          ? '...'
                          : 'Rs ' + _receivables.toStringAsFixed(0),
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _openStock,
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('Maujooda stock dekhein'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        CustomerLedgerPage(workspaceId: widget.workspaceId),
                  ),
                ),
                icon: const Icon(Icons.menu_book_outlined),
                label: const Text('Customer khata dekhein'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        SupplierLedgerPage(workspaceId: widget.workspaceId),
                  ),
                ),
                icon: const Icon(Icons.account_balance_outlined),
                label: const Text('Supplier khata dekhein'),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _addSale,
                icon: const Icon(Icons.point_of_sale),
                label: const Padding(
                  padding: EdgeInsets.all(13),
                  child: Text('Nayi paddy farokht'),
                ),
              ),
              const SizedBox(height: 10),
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
                  const Text(
                    'Recent kharid',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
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
                        entry.variety +
                            ' · ' +
                            entry.quantity.toString() +
                            ' ' +
                            entry.unit +
                            ' · Rs ' +
                            entry.rate.toStringAsFixed(0) +
                            ' per ' +
                            entry.unit,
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

class CustomerLedgerPage extends StatefulWidget {
  const CustomerLedgerPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<CustomerLedgerPage> createState() => _CustomerLedgerPageState();
}

class _CustomerLedgerPageState extends State<CustomerLedgerPage> {
  late Future<List<PaddySale>> _sales;
  @override
  void initState() {
    super.initState();
    _sales = PaddyLocalStore.instance.salesForWorkspace(widget.workspaceId);
  }

  Future<void> _showPaymentHistory(BuildContext context, PaddySale sale) async {
    final payments = await PaddyLocalStore.instance.paymentsForSale(
      widget.workspaceId,
      sale.id,
    );
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(sale.customer + ' · Payment history'),
        content: SizedBox(
          width: double.maxFinite,
          child: payments.isEmpty
              ? const Text('Abhi payment history nahi.')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final payment in payments)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Rs ' + payment.amount.toStringAsFixed(2)),
                        subtitle: Text(payment.createdAt.toLocal().toString()),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Band karein'),
          ),
        ],
      ),
    );
  }

  Future<void> _receivePayment(BuildContext context, PaddySale sale) async {
    final controller = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(sale.customer + ' se payment'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText:
                'Wasool raqam (max Rs ' + sale.balance.toStringAsFixed(2) + ')',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text.trim());
              if (value != null && value > 0 && value <= sale.balance) {
                Navigator.pop(ctx, value);
              }
            },
            child: const Text('Agay'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (amount == null || !mounted) return;
    try {
      await PaddyLocalStore.instance.receiveCustomerPayment(
        id:
            DateTime.now().microsecondsSinceEpoch.toString() +
            '-' +
            Random.secure().nextInt(1 << 32).toString(),
        workspaceId: widget.workspaceId,
        saleId: sale.id,
        amount: amount,
        createdAt: DateTime.now(),
      );
      if (mounted) {
        setState(() {
          _sales = PaddyLocalStore.instance.salesForWorkspace(
            widget.workspaceId,
          );
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Customer payment save ho gayi.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Customer khata')),
    body: FutureBuilder<List<PaddySale>>(
      future: _sales,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Customer khata load nahi ho saka.'));
        }
        final sales = snapshot.data ?? const <PaddySale>[];
        final accounts = <String, List<PaddySale>>{};
        for (final sale in sales) {
          accounts.putIfAbsent(sale.customer, () => []).add(sale);
        }
        if (accounts.isEmpty) {
          return const Center(
            child: Text('Abhi kisi customer ka khata nahi bana.'),
          );
        }
        final names = accounts.keys.toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final name in names)
              Builder(
                builder: (context) {
                  final entries = accounts[name]!;
                  final billed = entries.fold<double>(
                    0,
                    (sum, item) => sum + item.total,
                  );
                  final received = entries.fold<double>(
                    0,
                    (sum, item) => sum + item.paid,
                  );
                  final balance = billed - received;
                  return Card(
                    child: ExpansionTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text(name),
                      subtitle: Text(
                        'Kul bill Rs ' +
                            billed.toStringAsFixed(2) +
                            ' · Baqaya Rs ' +
                            balance.toStringAsFixed(2),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Wasool shuda'),
                                  Text('Rs ' + received.toStringAsFixed(2)),
                                ],
                              ),
                              const Divider(),
                              for (final entry in entries)
                                ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    entry.variety +
                                        ' · ' +
                                        entry.quantity.toString() +
                                        ' ' +
                                        entry.unit,
                                  ),
                                  subtitle: Text(
                                    'Bill Rs ' +
                                        entry.total.toStringAsFixed(2) +
                                        ' · Paid Rs ' +
                                        entry.paid.toStringAsFixed(2),
                                  ),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Rs ' +
                                            entry.balance.toStringAsFixed(2),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            _showPaymentHistory(context, entry),
                                        child: const Text('History'),
                                      ),
                                      if (entry.balance > 0)
                                        TextButton(
                                          onPressed: () =>
                                              _receivePayment(context, entry),
                                          child: const Text('Payment'),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        );
      },
    ),
  );
}

class SupplierLedgerPage extends StatefulWidget {
  const SupplierLedgerPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<SupplierLedgerPage> createState() => _SupplierLedgerPageState();
}

class _SupplierLedgerPageState extends State<SupplierLedgerPage> {
  late Future<List<SupplierAccount>> _accounts;
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _accounts = PaddyLocalStore.instance.supplierAccounts(widget.workspaceId);
  }

  Future<void> _showSupplierHistory(SupplierAccount account) async {
    final payments = await PaddyLocalStore.instance.supplierPaymentHistory(
      widget.workspaceId,
      account.supplier,
    );
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(account.supplier + ' · Payment history'),
        content: SizedBox(
          width: double.maxFinite,
          child: payments.isEmpty
              ? const Text('Abhi supplier payment history nahi.')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final payment in payments)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Rs ' + payment.amount.toStringAsFixed(2)),
                        subtitle: Text(payment.createdAt.toLocal().toString()),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Band karein'),
          ),
        ],
      ),
    );
  }

  Future<void> _paySupplier(SupplierAccount account) async {
    final controller = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(account.supplier + ' ko payment'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText:
                'Payment (max Rs ' + account.balance.toStringAsFixed(2) + ')',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text.trim());
              if (value != null && value > 0 && value <= account.balance) {
                Navigator.pop(ctx, value);
              }
            },
            child: const Text('Agay'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (amount == null || !mounted) return;
    try {
      await PaddyLocalStore.instance.addSupplierPayment(
        id:
            DateTime.now().microsecondsSinceEpoch.toString() +
            '-' +
            Random.secure().nextInt(1 << 32).toString(),
        workspaceId: widget.workspaceId,
        supplier: account.supplier,
        amount: amount,
        createdAt: DateTime.now(),
      );
      if (!mounted) return;
      setState(_refresh);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Supplier payment save ho gayi.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Supplier khata')),
    body: FutureBuilder<List<SupplierAccount>>(
      future: _accounts,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Supplier khata load nahi ho saka.'));
        }
        final accounts = snapshot.data ?? const <SupplierAccount>[];
        if (accounts.isEmpty) {
          return const Center(
            child: Text('Abhi supplier purchase record nahi.'),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final account in accounts)
              Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.store)),
                  title: Text(account.supplier),
                  subtitle: Text(
                    'Kharid Rs ' +
                        account.purchases.toStringAsFixed(2) +
                        ' · Paid Rs ' +
                        account.paid.toStringAsFixed(2),
                  ),
                  isThreeLine: true,
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () => _showSupplierHistory(account),
                        child: const Text('History'),
                      ),
                      if (account.balance > 0)
                        TextButton(
                          onPressed: () => _paySupplier(account),
                          child: const Text('Payment'),
                        )
                      else
                        Text(
                          'Clear',
                          style: TextStyle(color: Colors.green.shade700),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class StockPage extends StatefulWidget {
  const StockPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  late Future<List<PaddyStock>> _stock;
  @override
  void initState() {
    super.initState();
    _stock = PaddyLocalStore.instance.stockForWorkspace(widget.workspaceId);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Maujooda paddy stock')),
    body: FutureBuilder<List<PaddyStock>>(
      future: _stock,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Stock load nahi ho saka.'));
        }
        final rows = snapshot.data ?? const <PaddyStock>[];
        if (rows.isEmpty) {
          return const Center(child: Text('Abhi stock ka koi record nahi.'));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final item in rows)
              Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.grass)),
                  title: Text(item.variety),
                  subtitle: Text(
                    'Kharid: ${item.purchased} ${item.unit} · '
                    'Farokht: ${item.sold} ${item.unit}',
                  ),
                  isThreeLine: true,
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('Baqi'),
                      Text(
                        '${item.available} ${item.unit}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: item.available < 0 ? Colors.red : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class SaleEntryPage extends StatefulWidget {
  const SaleEntryPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<SaleEntryPage> createState() => _SaleEntryPageState();
}

class _SaleEntryPageState extends State<SaleEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _customer = TextEditingController();
  final _variety = TextEditingController();
  final _quantity = TextEditingController();
  final _rate = TextEditingController();
  final _paid = TextEditingController(text: '0');
  String _unit = 'Maund';
  bool _saving = false;
  String? _error;

  double? get _total {
    final q = double.tryParse(_quantity.text.trim());
    final r = double.tryParse(_rate.text.trim());
    if (q == null ||
        r == null ||
        !q.isFinite ||
        !r.isFinite ||
        q <= 0 ||
        r < 0) {
      return null;
    }
    return (q * r * 100).round() / 100;
  }

  @override
  void dispose() {
    _customer.dispose();
    _variety.dispose();
    _quantity.dispose();
    _rate.dispose();
    _paid.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Yeh maloomat zaroori hai' : null;

  String? _positive(String? value) {
    final n = double.tryParse(value?.trim() ?? '');
    return n == null || !n.isFinite || n <= 0 ? 'Sahi quantity likhein' : null;
  }

  String? _nonNegative(String? value) {
    final n = double.tryParse(value?.trim() ?? '');
    return n == null || !n.isFinite || n < 0 ? 'Sahi raqam likhein' : null;
  }

  String? _paidValidator(String? value) {
    final n = double.tryParse(value?.trim() ?? '');
    if (n == null || !n.isFinite || n < 0) return 'Paid raqam sahi likhein';
    if (_total != null && n > _total!)
      return 'Paid raqam total se zyada nahi ho sakti';
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final quantity = double.parse(_quantity.text.trim());
    final rate = double.parse(_rate.text.trim());
    final total = (quantity * rate * 100).round() / 100;
    final paid = double.parse(_paid.text.trim());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Farokht ki tasdeeq'),
        content: Text(
          'Customer: ' +
              _customer.text.trim() +
              '\n' +
              'Variety: ' +
              _variety.text.trim() +
              '\n' +
              'Quantity: ' +
              quantity.toString() +
              ' ' +
              _unit +
              '\n' +
              'Kul bill: Rs ' +
              total.toStringAsFixed(2) +
              '\n' +
              'Wasool: Rs ' +
              paid.toStringAsFixed(2) +
              '\n' +
              'Baqaya: Rs ' +
              (total - paid).toStringAsFixed(2) +
              '\n\nKya yeh entry save karni hai?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Wapas'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save karein'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final id =
          DateTime.now().microsecondsSinceEpoch.toString() +
          '-' +
          Random.secure().nextInt(1 << 32).toString();
      await PaddyLocalStore.instance.addSale(
        id: id,
        workspaceId: widget.workspaceId,
        customer: _customer.text,
        variety: _variety.text,
        quantity: quantity,
        unit: _unit,
        rate: rate,
        total: total,
        paid: paid,
        createdAt: DateTime.now(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        setState(() => _error = e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openDraftChat() async {
    final draft = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (_) => const EntryDraftChatPage(
          entryType: 'sale',
          workspaceId: widget.workspaceId,
        ),
      ),
    );
    if (draft == null || !mounted) return;
    setState(() {
      _customer.text = draft['party'] ?? _customer.text;
      _variety.text = draft['variety'] ?? _variety.text;
      _quantity.text = draft['quantity'] ?? _quantity.text;
      _rate.text = draft['rate'] ?? _rate.text;
      _paid.text = draft['paid'] ?? _paid.text;
      _unit = draft['unit'] ?? _unit;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nayi paddy farokht')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Customer ko paddy farokht',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _openDraftChat,
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Aik jumlay mein bol kar draft banayein'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _customer,
            decoration: const InputDecoration(
              labelText: 'Customer ka naam',
              border: OutlineInputBorder(),
              suffixIcon: VoiceInputButton(controller: _customer),
            ),
            validator: _required,
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _variety,
            decoration: const InputDecoration(
              labelText: 'Wohi variety naam jo kharid mein hai',
              border: OutlineInputBorder(),
              suffixIcon: VoiceInputButton(controller: _variety),
            ),
            validator: _required,
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _unit,
            decoration: const InputDecoration(
              labelText: 'Unit',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'Maund', child: Text('Maund')),
              DropdownMenuItem(value: 'Kg', child: Text('Kilogram (Kg)')),
              DropdownMenuItem(value: 'Bora', child: Text('Bora / Bag')),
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
              labelText: 'Quantity (' + _unit + ')',
              border: const OutlineInputBorder(),
              suffixIcon: VoiceInputButton(controller: _quantity),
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
              suffixIcon: VoiceInputButton(controller: _rate),
            ),
            validator: _nonNegative,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _paid,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Abhi kitni payment mili? (Rs)',
              border: OutlineInputBorder(),
              suffixIcon: VoiceInputButton(controller: _paid),
            ),
            validator: _paidValidator,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Kul bill: Rs ${(_total ?? 0).toStringAsFixed(2)}'),
                  const SizedBox(height: 5),
                  Text(
                    'Customer ka baqaya: Rs ${((_total ?? 0) - (double.tryParse(_paid.text) ?? 0)).toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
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
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save),
            label: Padding(
              padding: const EdgeInsets.all(13),
              child: Text(
                _saving ? 'Save ho raha hai...' : 'Farokht save karein',
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Stock available na ho to sale save nahi hogi. Quantity aur unit kharid ke record se match honi chahiye.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, fontSize: 13),
          ),
        ],
      ),
    ),
  );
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
    _entries = PaddyLocalStore.instance.purchasesForWorkspace(
      widget.workspaceId,
    );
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
            final dateLabel =
                date.day.toString().padLeft(2, '0') +
                '/' +
                date.month.toString().padLeft(2, '0') +
                '/' +
                date.year.toString();
            return Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.grass)),
                title: Text(entry.supplier),
                subtitle: Text(
                  entry.variety +
                      ' · ' +
                      entry.quantity.toString() +
                      ' ' +
                      entry.unit +
                      '\n' +
                      dateLabel,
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
          Text(
            value,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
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
    if (q == null ||
        r == null ||
        !q.isFinite ||
        !r.isFinite ||
        q <= 0 ||
        r < 0) {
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
          'Supplier: ' +
              _supplier.text.trim() +
              '\n' +
              'Variety: ' +
              _variety.text.trim() +
              '\n' +
              'Wazan: ' +
              quantity.toString() +
              ' ' +
              _unit +
              '\n' +
              'Rate: Rs ' +
              rate.toStringAsFixed(2) +
              ' per ' +
              _unit +
              '\n' +
              'Kul raqam: Rs ' +
              total.toStringAsFixed(2) +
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
      final id =
          DateTime.now().microsecondsSinceEpoch.toString() +
          '-' +
          Random.secure().nextInt(1 << 32).toString();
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
      if (mounted)
        setState(() => _error = 'Record save nahi hua: ' + e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openDraftChat() async {
    final draft = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (_) => const EntryDraftChatPage(
          entryType: 'purchase',
          workspaceId: widget.workspaceId,
        ),
      ),
    );
    if (draft == null || !mounted) return;
    setState(() {
      _supplier.text = draft['party'] ?? _supplier.text;
      _variety.text = draft['variety'] ?? _variety.text;
      _quantity.text = draft['quantity'] ?? _quantity.text;
      _rate.text = draft['rate'] ?? _rate.text;
      _unit = draft['unit'] ?? _unit;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nayi paddy kharid')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Kharid ki tafseel',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _openDraftChat,
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Aik jumlay mein bol kar draft banayein'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _supplier,
            decoration: const InputDecoration(
              labelText: 'Supplier / Bechnay walay ka naam',
              border: OutlineInputBorder(),
              suffixIcon: VoiceInputButton(controller: _supplier),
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
              suffixIcon: VoiceInputButton(controller: _variety),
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
            onChanged: (v) {
              if (v != null) setState(() => _unit = v);
            },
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
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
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
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save),
            label: Padding(
              padding: const EdgeInsets.all(13),
              child: Text(
                _saving ? 'Save ho raha hai...' : 'Kharid save karein',
              ),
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
