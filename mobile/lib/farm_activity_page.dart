import 'package:flutter/material.dart';

import 'data/farm_activity_record.dart';
import 'farm_harvest_page.dart';
import 'data/farmer_record.dart';
import 'data/farmer_repository.dart';
import 'data/purchase_record.dart';

class FarmSeasonActivityPage extends StatefulWidget {
  const FarmSeasonActivityPage({super.key, required this.repository, required this.season});
  final FarmerRepository repository;
  final CropSeason season;

  @override
  State<FarmSeasonActivityPage> createState() => _FarmSeasonActivityPageState();
}

class _FarmSeasonActivityPageState extends State<FarmSeasonActivityPage> {
  late Future<List<FarmActivity>> _activities;
  late Future<int> _expenseTotal;
  late Future<List<FarmExpenseBreakdownLine>> _expenseBreakdown;

  static const _types = [
    'Land preparation', 'Seed', 'Fertilizer', 'Spray',
    'Irrigation', 'Labour', 'Machinery', 'Transport', 'Other',
  ];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _activities = widget.repository.listActivities(widget.season.id!);
    _expenseTotal = widget.repository.getSeasonExpensePaisa(widget.season.id!);
    _expenseBreakdown = widget.repository.getSeasonExpenseBreakdown(widget.season.id!);
  }

  Future<void> _refresh() async {
    setState(_reload);
    await Future.wait([_activities, _expenseTotal]);
  }

  Future<void> _addActivity() async {
    final description = TextEditingController();
    final amount = TextEditingController(text: '0');
    final quantity = TextEditingController();
    final date = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
    String type = 'Irrigation';
    String unit = 'Hour';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Nayi activity / kharcha'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Activity'),
                  items: _types.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                  onChanged: (v) => setDialogState(() => type = v ?? type),
                ),
                TextField(controller: description, decoration: const InputDecoration(labelText: 'Tafseel (misal: tube-well pani)')),
                TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Kharcha PKR (0 agar kharcha nahi)')),
                TextField(controller: quantity, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Quantity (optional)')),
                DropdownButtonFormField<String>(
                  initialValue: unit,
                  decoration: const InputDecoration(labelText: 'Quantity unit'),
                  items: const ['Hour', 'Day', 'Litre', 'Kg', 'Bag', 'Trip', 'Acre'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                  onChanged: (v) => setDialogState(() => unit = v ?? unit),
                ),
                TextField(controller: date, decoration: const InputDecoration(labelText: 'Date (YYYY-MM-DD)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Activity save karein')),
          ],
        ),
      ),
    );

    if (saved == true) {
      try {
        await widget.repository.addActivity(
          seasonId: widget.season.id!,
          activityType: type,
          description: description.text,
          amount: amount.text,
          quantity: quantity.text,
          unit: unit,
          occurredOn: date.text,
        );
        if (!mounted) return;
        await _refresh();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error.toString().replaceFirst('Invalid argument(s): ', ''))),
          );
        }
      }
    }
    description.dispose();
    amount.dispose();
    quantity.dispose();
    date.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Khet activities')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _addActivity,
          icon: const Icon(Icons.add),
          label: const Text('Nayi activity'),
        ),
        body: FutureBuilder<List<FarmActivity>>(
          future: _activities,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return const Center(child: Text('Activities load nahi ho sakin.'));
            }
            final entries = snapshot.data!;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              children: [
                Card(child: ListTile(
                  leading: const Icon(Icons.grass),
                  title: Text('${widget.season.crop} ${widget.season.variety}'.trim()),
                  subtitle: Text(widget.season.season),
                )),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.agriculture),
                    title: const Text('Harvest, paidawar aur munafa'),
                    subtitle: const Text('Katai, fasal ki income aur season ka net hisaab'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => FarmSeasonHarvestPage(
                          repository: widget.repository,
                          season: widget.season,
                        ),
                      ),
                    ),
                  ),
                ),
                FutureBuilder<int>(
                  future: _expenseTotal,
                  builder: (context, total) => Card(child: ListTile(
                    leading: const Icon(Icons.account_balance_wallet),
                    title: const Text('Season ka total kharcha'),
                    subtitle: Text('PKR ${formatPaisa(total.data ?? 0)}'),
                  )),
                ),
                FutureBuilder<List<FarmExpenseBreakdownLine>>(
                  future: _expenseBreakdown,
                  builder: (context, breakdown) {
                    final lines = breakdown.data ?? const <FarmExpenseBreakdownLine>[];
                    if (lines.isEmpty) return const SizedBox.shrink();
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Kharcha category ke mutabiq', style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 8),
                            ...lines.map((line) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(line.activityType),
                              subtitle: Text('${line.entryCount} entries'),
                              trailing: Text('PKR ${formatPaisa(line.amountPaisa)}'),
                            )),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                if (entries.isEmpty)
                  const Card(child: Padding(
                    padding: EdgeInsets.all(18),
                    child: Text('Abhi koi activity record nahi hui. Nayi activity add karein.'),
                  ))
                else
                  ...entries.map((entry) => Card(child: ListTile(
                    leading: Icon(_iconFor(entry.activityType)),
                    title: Text(entry.activityType),
                    subtitle: Text(
                      "${entry.description}\n${entry.occurredOn}${entry.quantityMilli == null ? '' : ' • ${entry.quantityMilli! / 1000} ${entry.unit}'}",
                    ),
                    isThreeLine: true,
                    trailing: Text('PKR\n${formatPaisa(entry.amountPaisa)}', textAlign: TextAlign.end),
                  ))),
              ],
            );
          },
        ),
      );

  IconData _iconFor(String type) => switch (type) {
        'Irrigation' => Icons.water_drop,
        'Seed' => Icons.grass,
        'Fertilizer' => Icons.eco,
        'Spray' => Icons.pest_control,
        'Labour' => Icons.people,
        'Machinery' => Icons.agriculture,
        _ => Icons.receipt_long,
      };
}
