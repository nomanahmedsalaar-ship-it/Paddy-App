import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'local_store.dart';

class FarmDetailedReportPage extends StatefulWidget {
  const FarmDetailedReportPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<FarmDetailedReportPage> createState() => _FarmDetailedReportPageState();
}

class _FarmDetailedReportPageState extends State<FarmDetailedReportPage> {
  bool _loading = true;
  List<Map<String, Object?>> _seasons = [];
  List<Map<String, Object?>> _expenses = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await PaddyLocalStore.instance.database;
    final seasons = await db.rawQuery(
      '''
      SELECT c.id, c.crop, c.plot_name, c.season, c.sowing_date,
        COALESCE((SELECT SUM(total_paisa) FROM farm_crop_sales s
          WHERE s.workspace_id = c.workspace_id AND s.crop_season_id = c.id), 0) AS sales_paisa,
        COALESCE((SELECT SUM(paid_paisa) FROM farm_crop_sales s
          WHERE s.workspace_id = c.workspace_id AND s.crop_season_id = c.id), 0) AS collected_paisa,
        COALESCE((SELECT SUM(total_paisa - paid_paisa) FROM farm_crop_sales s
          WHERE s.workspace_id = c.workspace_id AND s.crop_season_id = c.id), 0) AS due_paisa,
        COALESCE((SELECT SUM(amount_paisa) FROM farm_expenses e
          WHERE e.workspace_id = c.workspace_id AND e.crop_season_id = c.id), 0) AS direct_expense_paisa,
        COALESCE((SELECT SUM(cost_paisa) FROM farm_activities a
          WHERE a.workspace_id = c.workspace_id AND a.crop_season_id = c.id), 0) AS activity_cost_paisa
      FROM crop_seasons c WHERE c.workspace_id = ? ORDER BY c.sowing_date DESC
    ''',
      [widget.workspaceId],
    );
    final expenses = await db.rawQuery(
      '''
      SELECT crop_season_id, category, SUM(amount_paisa) AS amount_paisa
      FROM farm_expenses WHERE workspace_id = ? AND crop_season_id IS NOT NULL
      GROUP BY crop_season_id, category ORDER BY category COLLATE NOCASE
    ''',
      [widget.workspaceId],
    );
    if (!mounted) return;
    setState(() {
      _seasons = seasons;
      _expenses = expenses;
      _loading = false;
    });
  }

  int _v(Map<String, Object?> row, String key) =>
      (row[key] as num?)?.toInt() ?? 0;
  String _money(int paisa) => 'Rs ${(paisa / 100).toStringAsFixed(2)}';

  Future<void> _copyCsv() async {
    final lines = <String>[
      'Crop,Plot,Season,Sale Total,Collected,Receivable,Direct Expenses,Activity Costs,Estimated Profit',
    ];
    for (final row in _seasons) {
      final direct = _v(row, 'direct_expense_paisa');
      final activity = _v(row, 'activity_cost_paisa');
      final sales = _v(row, 'sales_paisa');
      String cell(Object? value) =>
          '"${(value ?? '').toString().replaceAll('"', '""')}"';
      lines.add(
        [
          cell(row['crop']),
          cell(row['plot_name']),
          cell(row['season']),
          (sales / 100).toStringAsFixed(2),
          (_v(row, 'collected_paisa') / 100).toStringAsFixed(2),
          (_v(row, 'due_paisa') / 100).toStringAsFixed(2),
          (direct / 100).toStringAsFixed(2),
          (activity / 100).toStringAsFixed(2),
          ((sales - direct - activity) / 100).toStringAsFixed(2),
        ].join(','),
      );
    }
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'CSV report copy ho gayi. Excel mein paste kar sakte hain.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Tafseeli season report'),
      actions: [
        IconButton(
          tooltip: 'CSV copy karein',
          onPressed: _loading ? null : _copyCsv,
          icon: const Icon(Icons.copy_all),
        ),
      ],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Sale total aur cash wasooli alag hain. Munafa sale total se nikala gaya hai; yeh cash balance nahi.',
                ),
                const SizedBox(height: 12),
                if (_seasons.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Abhi koi season report mojood nahi.'),
                    ),
                  ),
                for (final row in _seasons)
                  Builder(
                    builder: (context) {
                      final sales = _v(row, 'sales_paisa');
                      final collected = _v(row, 'collected_paisa');
                      final due = _v(row, 'due_paisa');
                      final direct = _v(row, 'direct_expense_paisa');
                      final activity = _v(row, 'activity_cost_paisa');
                      final profit = sales - direct - activity;
                      final categories = _expenses.where(
                        (e) => e['crop_season_id'] == row['id'],
                      );
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${row['crop']} · ${row['plot_name']}',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text('${row['season']} season'),
                              const Divider(),
                              _line('Sale total', sales),
                              _line('Cash wasooli', collected),
                              _line('Buyer se baqaya', due),
                              const Divider(),
                              _line('Darj shuda expenses', direct),
                              _line('Activities ke costs', activity),
                              if (categories.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                const Text(
                                  'Expense category breakdown',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                for (final item in categories)
                                  _line(
                                    '  ${item['category']}',
                                    _v(item, 'amount_paisa'),
                                  ),
                              ],
                              const Divider(),
                              _line(
                                'Andazati munafa / nuqsan',
                                profit,
                                strong: true,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _copyCsv,
                    icon: const Icon(Icons.table_view),
                    label: const Text('CSV copy karein — Excel mein kholein'),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Note: Sirf crop season se linked expenses shamil hain. Khet ke woh kharche jo kisi season se link nahi, general farm expenses hain.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
  );

  Widget _line(String label, int paisa, {bool strong = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: strong ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        Text(
          _money(paisa),
          style: TextStyle(
            fontWeight: strong ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    ),
  );
}
