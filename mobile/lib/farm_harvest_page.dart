import 'package:flutter/material.dart';

import 'data/farm_harvest_record.dart';
import 'data/farmer_record.dart';
import 'data/farmer_repository.dart';
import 'data/purchase_record.dart';

class FarmSeasonHarvestPage extends StatefulWidget {
  const FarmSeasonHarvestPage({super.key, required this.repository, required this.season});
  final FarmerRepository repository;
  final CropSeason season;

  @override
  State<FarmSeasonHarvestPage> createState() => _FarmSeasonHarvestPageState();
}

class _FarmSeasonHarvestPageState extends State<FarmSeasonHarvestPage> {
  late Future<_HarvestOverview> _overview;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _overview = _load();

  Future<_HarvestOverview> _load() async {
    final results = await Future.wait([
      widget.repository.listHarvests(widget.season.id!),
      widget.repository.listFarmIncome(widget.season.id!),
      widget.repository.getSeasonFinancialSummary(widget.season.id!),
      widget.repository.getSeasonYieldSummary(widget.season.id!),
    ]);
    return _HarvestOverview(
      results[0] as List<HarvestRecord>,
      results[1] as List<FarmIncomeRecord>,
      results[2] as FarmSeasonFinancialSummary,
      results[3] as FarmSeasonYieldSummary,
    );
  }

  Future<void> _refresh() async {
    setState(_reload);
    await _overview;
  }

  Future<void> _addHarvest() async {
    final quantity = TextEditingController();
    final quality = TextEditingController();
    final notes = TextEditingController();
    final date = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
    String unit = 'Maund';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Nayi paidawar / harvest'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: quantity, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Total paidawar')),
              DropdownButtonFormField<String>(
                initialValue: unit,
                decoration: const InputDecoration(labelText: 'Unit'),
                items: const ['Maund', 'Kg', 'Bora'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) => setDialogState(() => unit = v ?? unit),
              ),
              TextField(controller: quality, decoration: const InputDecoration(labelText: 'Quality / grade (optional)')),
              TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes (optional)')),
              TextField(controller: date, decoration: const InputDecoration(labelText: 'Harvest date (YYYY-MM-DD)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Paidawar save karein')),
          ],
        ),
      ),
    );
    if (saved == true) {
      try {
        await widget.repository.addHarvest(
          seasonId: widget.season.id!,
          quantity: quantity.text,
          unit: unit,
          quality: quality.text,
          notes: notes.text,
          harvestedOn: date.text,
        );
        if (!mounted) return;
        await _refresh();
      } catch (error) {
        if (mounted) _showError(error);
      }
    }
    quantity.dispose();
    quality.dispose();
    notes.dispose();
    date.dispose();
  }

  Future<void> _addIncome(List<HarvestRecord> harvests) async {
    final buyer = TextEditingController();
    final description = TextEditingController(text: 'Fasal ki bikri');
    final amount = TextEditingController();
    final quantity = TextEditingController();
    final date = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
    String unit = 'Maund';
    int? selectedHarvestId;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Fasal ki income'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: buyer, decoration: const InputDecoration(labelText: 'Buyer / khareedaar (optional)')),
              if (harvests.isNotEmpty)
                DropdownButtonFormField<int?>(
                  initialValue: selectedHarvestId,
                  decoration: const InputDecoration(labelText: 'Harvest se link (optional)'),
                  items: [
                    ...harvests.map((record) => DropdownMenuItem<int?>(
                      value: record.id,
                      child: Text('Harvest #${record.id} — ${_formatMilli(record.quantityMilli)} ${record.unit}'),
                    )),
                  ],
                  onChanged: (value) => setDialogState(() => selectedHarvestId = value),
                ),
              TextField(controller: description, decoration: const InputDecoration(labelText: 'Tafseel')),
              TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Total income (PKR)')),
              TextField(controller: quantity, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Sold quantity (optional)')),
              DropdownButtonFormField<String>(
                initialValue: unit,
                decoration: const InputDecoration(labelText: 'Sold unit'),
                items: const ['Maund', 'Kg', 'Bora'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) => setDialogState(() => unit = v ?? unit),
              ),
              TextField(controller: date, decoration: const InputDecoration(labelText: 'Sale date (YYYY-MM-DD)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Income save karein')),
          ],
        ),
      ),
    );
    if (saved == true) {
      try {
        await widget.repository.addFarmIncome(
          seasonId: widget.season.id!,
          harvestId: selectedHarvestId,
          buyer: buyer.text,
          description: description.text,
          amount: amount.text,
          quantity: quantity.text,
          unit: unit,
          saleOn: date.text,
        );
        if (!mounted) return;
        await _refresh();
      } catch (error) {
        if (mounted) _showError(error);
      }
    }
    buyer.dispose();
    description.dispose();
    amount.dispose();
    quantity.dispose();
    date.dispose();
  }

  Future<void> _correctHarvest(HarvestRecord record) async {
    final quantity = TextEditingController(
      text: _formatMilli(record.effectiveQuantityMilli ?? record.quantityMilli),
    );
    final reason = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Harvest quantity correction'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: quantity, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Correct quantity')),
          TextField(controller: reason, maxLines: 2, decoration: const InputDecoration(labelText: 'Correction reason (required)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save correction')),
        ],
      ),
    );
    if (saved == true) {
      try {
        await widget.repository.correctHarvestQuantity(
          harvestId: record.id!,
          correctedQuantity: quantity.text,
          reason: reason.text,
        );
        if (mounted) await _refresh();
      } catch (error) {
        if (mounted) _showError(error);
      }
    }
    quantity.dispose();
    reason.dispose();
  }

  Future<void> _correctIncome(FarmIncomeRecord record) async {
    final amount = TextEditingController(
      text: formatPaisa(record.effectiveAmountPaisa ?? record.amountPaisa),
    );
    final reason = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Income amount correction'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Correct income (PKR)')),
          TextField(controller: reason, maxLines: 2, decoration: const InputDecoration(labelText: 'Correction reason (required)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save correction')),
        ],
      ),
    );
    if (saved == true) {
      try {
        await widget.repository.correctFarmIncomeAmount(
          incomeId: record.id!,
          correctedAmount: amount.text,
          reason: reason.text,
        );
        if (mounted) await _refresh();
      } catch (error) {
        if (mounted) _showError(error);
      }
    }
    amount.dispose();
    reason.dispose();
  }

  Future<void> _showCorrectionHistory({
    required String recordType,
    required int recordId,
  }) async {
    final history = await widget.repository.listFarmRecordCorrections(
      recordType: recordType,
      recordId: recordId,
    );
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Correction history'),
        content: SizedBox(
          width: double.maxFinite,
          child: history.isEmpty
              ? const Text('Is record ki koi correction nahi hui.')
              : ListView(
                  shrinkWrap: true,
                  children: history.map((item) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      recordType == 'harvest'
                          ? '\${_formatMilli(item.previousValue)} → \${_formatMilli(item.correctedValue)}'
                          : 'PKR \${formatPaisa(item.previousValue)} → PKR \${formatPaisa(item.correctedValue)}',
                    ),
                    subtitle: Text('\${item.reason}\\n\${item.createdAt}'),
                  )).toList(),
                ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
        ],
      ),
    );
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(error.toString().replaceFirst('Invalid argument(s): ', '')),
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Paidawar aur munafa')),
    body: FutureBuilder<_HarvestOverview>(
      future: _overview,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return const Center(child: Text('Harvest records load nahi ho sakay.'));
        }
        final data = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(child: ListTile(
              leading: const Icon(Icons.grass),
              title: Text('${widget.season.crop} ${widget.season.variety}'.trim()),
              subtitle: Text(widget.season.season),
            )),
            Card(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Season ka hisaab', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                _SummaryLine(label: 'Kul income', value: 'PKR ${formatPaisa(data.summary.incomePaisa)}'),
                _SummaryLine(label: 'Kul kharcha', value: 'PKR ${formatPaisa(data.summary.expensePaisa)}'),
                const Divider(),
                _SummaryLine(label: 'Net munafa / nuqsan', value: 'PKR ${formatPaisa(data.summary.netPaisa)}', bold: true),
                const Divider(),
                _SummaryLine(
                  label: 'Income per ${data.summary.areaUnit}',
                  value: 'PKR ${formatPaisa(data.summary.incomePerAreaPaisa)}',
                ),
                _SummaryLine(
                  label: 'Kharcha per ${data.summary.areaUnit}',
                  value: 'PKR ${formatPaisa(data.summary.expensePerAreaPaisa)}',
                ),
                _SummaryLine(
                  label: 'Net per ${data.summary.areaUnit}',
                  value: 'PKR ${formatPaisa(data.summary.netPerAreaPaisa)}',
                  bold: true,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Yeh darj income minus darj kharchay hain. Jo kharcha ya udhaar enter nahi hoga, woh hisaab mein shamil nahi.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ]),
            )),
            Card(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Per-acre / per-hectare paidawar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Text('Khet ka raqba: ${_formatMilli(data.yieldSummary.areaMilli)} ${data.yieldSummary.areaUnit}'),
                const SizedBox(height: 8),
                if (data.yieldSummary.lines.isEmpty)
                  const Text('Yield calculate karne ke liye pehle harvest record karein.')
                else ...[
                  ...data.yieldSummary.lines.map((line) => _SummaryLine(
                    label: '${line.unit} per ${data.yieldSummary.areaUnit}',
                    value: '${_formatMilli(line.yieldPerAreaMilli)} ${line.unit}',
                    bold: true,
                  )),
                  const SizedBox(height: 4),
                  const Text(
                    'Mukhtalif units (Maund, Kg, Bora) ko aapas mein convert ya mix nahi kiya gaya.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ]),
            )),
            Row(children: [
              Expanded(child: FilledButton.icon(onPressed: _addHarvest, icon: const Icon(Icons.agriculture), label: const Text('Harvest add'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(onPressed: () => _addIncome(data.harvests), icon: const Icon(Icons.payments), label: const Text('Income add'))),
            ]),
            const SizedBox(height: 16),
            const Text('Paidawar records', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            if (data.harvests.isEmpty)
              const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Abhi harvest record nahi hua.')))
            else
              ...data.harvests.map((record) => Card(child: ListTile(
                leading: const Icon(Icons.grass),
                title: Text('\${_formatMilli(record.effectiveQuantityMilli ?? record.quantityMilli)} \${record.unit}'),
                subtitle: Text('\${record.harvestedOn}\${record.quality.isEmpty ? '' : ' • \${record.quality}'}\${record.notes.isEmpty ? '' : '\\n\${record.notes}'}\${record.correctionCount == 0 ? '' : '\\n\${record.correctionCount} correction(s)'}'),
                isThreeLine: true,
                trailing: PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'correct') _correctHarvest(record);
                    if (value == 'history') _showCorrectionHistory(recordType: 'harvest', recordId: record.id!);
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'correct', child: Text('Correct quantity')),
                    PopupMenuItem(value: 'history', child: Text('Correction history')),
                  ],
                ),
              ))),
            const SizedBox(height: 16),
            const Text('Income records', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            if (data.income.isEmpty)
              const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Abhi fasal ki income record nahi hui.')))
            else
              ...data.income.map((record) => Card(child: ListTile(
                leading: const Icon(Icons.payments),
                title: Text('PKR \${formatPaisa(record.effectiveAmountPaisa ?? record.amountPaisa)}'),
                subtitle: Text('\${record.description}\${record.buyer.isEmpty ? '' : ' • \${record.buyer}'}\\n\${record.saleOn}\${record.quantityMilli == null ? '' : ' • \${_formatMilli(record.quantityMilli!)} \${record.unit}'}\${record.correctionCount == 0 ? '' : '\\n\${record.correctionCount} correction(s)'}'),
                isThreeLine: true,
                trailing: PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'correct') _correctIncome(record);
                    if (value == 'history') _showCorrectionHistory(recordType: 'income', recordId: record.id!);
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'correct', child: Text('Correct income')),
                    PopupMenuItem(value: 'history', child: Text('Correction history')),
                  ],
                ),
              ))),
          ],
        );
      },
    ),
  );

  String _formatMilli(int value) => '${value ~/ 1000}.${(value % 1000).toString().padLeft(3, '0')}';
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.label, required this.value, this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(children: [
      Expanded(child: Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal))),
      Text(value, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
    ]),
  );
}

class _HarvestOverview {
  const _HarvestOverview(this.harvests, this.income, this.summary, this.yieldSummary);
  final List<HarvestRecord> harvests;
  final List<FarmIncomeRecord> income;
  final FarmSeasonFinancialSummary summary;
  final FarmSeasonYieldSummary yieldSummary;
}
