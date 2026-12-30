import 'package:material_ui/material_ui.dart';

import 'auth_flow.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PaddyApp());
}

class PaddyApp extends StatelessWidget {
  const PaddyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Paddy App — Digital Munshi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF246B45)),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F8F5),
      ),
      home: AuthGate(
        homeBuilder:
            (context, onLogout, workspaces) =>
                WorkspacePage(onLogout: onLogout, workspaces: workspaces),
      ),
    );
  }
}

class WorkspacePage extends StatelessWidget {
  const WorkspacePage({this.onLogout, this.workspaces = const [], super.key});

  final Future<void> Function()? onLogout;
  final List<Map<String, dynamic>> workspaces;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paddy App'),
        centerTitle: false,
        actions: [
          if (onLogout != null)
            IconButton(
              tooltip: 'Logout',
              onPressed: onLogout,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              const Text(
                'Digital Munshi',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Apna kaam asaan alfaaz mein record karein.',
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 28),
              if (workspaces.isEmpty && onLogout == null) ...[
                _WorkspaceCard(
                  title: 'Tijarat / Trader',
                  subtitle: 'Kharid, farokht, stock aur hisaab',
                  icon: Icons.storefront,
                  onTap:
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MunshiHome(workspace: 'Trader'),
                        ),
                      ),
                ),
                const SizedBox(height: 16),
                _WorkspaceCard(
                  title: 'Zaraat / Farmer',
                  subtitle: 'Zameen, fasal, pani aur kharcha',
                  icon: Icons.agriculture,
                  onTap:
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MunshiHome(workspace: 'Farmer'),
                        ),
                      ),
                ),
              ] else if (workspaces.isEmpty) ...[
                const Text(
                  'Is account ke liye koi active workspace nahi mila. Dobara login karein ya administrator se rabta karein.',
                  textAlign: TextAlign.center,
                ),
              ] else ...[
                for (final workspace in workspaces)
                  Builder(
                    builder: (context) {
                      final name = workspace['name'] as String? ?? 'Workspace';
                      final type =
                          workspace['workspace_type'] as String? ?? 'mixed';
                      final role = workspace['role'] as String? ?? 'member';
                      final displayType = switch (type) {
                        'farmer' => 'Farmer',
                        'trader' => 'Trader',
                        _ => 'Mixed',
                      };
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _WorkspaceCard(
                          title: name,
                          subtitle: '$displayType · $role',
                          icon:
                              type == 'trader'
                                  ? Icons.storefront
                                  : Icons.agriculture,
                          onTap:
                              () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => MunshiHome(
                                        workspace: displayType,
                                        workspaceName: name,
                                      ),
                                ),
                              ),
                        ),
                      );
                    },
                  ),
              ],
              const Spacer(),
              const Text(
                'Preview mode: cloud sync aur permanent ledger abhi tayyar nahi.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ],
          ),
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
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Row(
          children: [
            Icon(icon, size: 42, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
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
  const MunshiHome({super.key, required this.workspace, this.workspaceName});

  final String workspace;
  final String? workspaceName;

  @override
  Widget build(BuildContext context) {
    final traderActions = [
      'Nayi kharid',
      'Nayi farokht',
      'Payment',
      'Stock dekhein',
      'Khata',
    ];
    final farmerActions = [
      'Naya khet',
      'Fasal diary',
      'Pani / Aabpashi',
      'Kharcha',
      'Paidawar',
    ];
    final actions =
        workspace == 'Trader'
            ? traderActions
            : workspace == 'Mixed'
            ? [...traderActions, ...farmerActions]
            : farmerActions;
    return Scaffold(
      appBar: AppBar(
        title: Text(workspaceName ?? '$workspace — Digital Munshi'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Aaj aap kya karna chahte hain?',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: ListView.separated(
                itemCount: actions.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder:
                    (context, index) => SizedBox(
                      height: 68,
                      child: OutlinedButton(
                        onPressed:
                            workspace != 'Farmer' && index == 0
                                ? () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const PurchaseEntryPage(),
                                  ),
                                )
                                : () => ScaffoldMessenger.of(
                                  context,
                                ).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Yeh feature abhi tayyar ho raha hai.',
                                    ),
                                  ),
                                ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            actions[index],
                            style: const TextStyle(fontSize: 18),
                          ),
                        ),
                      ),
                    ),
              ),
            ),
            FilledButton.icon(
              onPressed:
                  () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Voice Munshi aglay development phase mein.',
                      ),
                    ),
                  ),
              icon: const Icon(Icons.mic),
              label: const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Munshi se baat karein',
                  style: TextStyle(fontSize: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PurchaseEntryPage extends StatefulWidget {
  const PurchaseEntryPage({super.key});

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

  double? get _total {
    final quantity = double.tryParse(_quantityController.text.trim());
    final rate = double.tryParse(_rateController.text.trim());
    if (quantity == null || rate == null || quantity <= 0 || rate < 0) {
      return null;
    }
    return quantity * rate;
  }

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
    final number = double.tryParse(value?.trim() ?? '');
    if (number == null || !number.isFinite || number <= 0) {
      return 'Sahi number likhein (zero se bara)';
    }
    return null;
  }

  String? _nonNegativeNumber(String? value) {
    final number = double.tryParse(value?.trim() ?? '');
    if (number == null || !number.isFinite || number < 0) {
      return 'Sahi rate likhein';
    }
    return null;
  }

  Future<void> _confirmEntry() async {
    if (!_formKey.currentState!.validate()) return;
    final total = _total!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Kharid ki tasdeeq'),
            content: Text(
              'Supplier: ${_supplierController.text.trim()}\n'
              'Variety: ${_varietyController.text.trim()}\n'
              'Wazan: ${_quantityController.text.trim()} $_unit\n'
              'Rate: PKR ${_rateController.text.trim()} per $_unit\n'
              'Kul raqam: PKR ${total.toStringAsFixed(2)}\n\n'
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
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Tafseel tasdeeq ho gayi. Demo mein record database mein save nahi hua.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nayi paddy kharid')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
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
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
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
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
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
                    const Text('Kul raqam', style: TextStyle(fontSize: 16)),
                    const SizedBox(height: 6),
                    Text(
                      _total == null
                          ? 'Quantity aur rate likhein'
                          : 'PKR ${_total!.toStringAsFixed(2)}',
                      key: const ValueKey('purchase-total'),
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Hisab: quantity × rate. Unit conversion istemal nahi ho rahi.',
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
                child: Text(
                  'Tafseel check aur tasdeeq karein',
                  style: TextStyle(fontSize: 17),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Yeh abhi demo entry hai. Tasdeeq ke baad bhi database mein save nahi hoti.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
