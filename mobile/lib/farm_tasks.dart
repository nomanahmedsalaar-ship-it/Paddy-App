import 'package:flutter/material.dart';

import 'local_store.dart';

class FarmTasksPage extends StatefulWidget {
  const FarmTasksPage({super.key, required this.workspaceId});
  final String workspaceId;
  @override
  State<FarmTasksPage> createState() => _FarmTasksPageState();
}

class _FarmTasksPageState extends State<FarmTasksPage> {
  bool _loading = true;
  List<Map<String, Object?>> _tasks = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await PaddyLocalStore.instance.farmTasks(widget.workspaceId);
    if (!mounted) return;
    setState(() {
      _tasks = rows;
      _loading = false;
    });
  }

  Future<void> _add() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _FarmTaskEntry(workspaceId: widget.workspaceId),
      ),
    );
    if (saved == true) await _load();
  }

  Future<void> _status(Map<String, Object?> task, String status) async {
    await PaddyLocalStore.instance.updateFarmTaskStatus(
      workspaceId: widget.workspaceId,
      taskId: task['id'] as String,
      status: status,
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final pending = _tasks.where((t) => t['status'] == 'pending').toList();
    final done = _tasks.where((t) => t['status'] == 'done').toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Fasal schedule aur reminders')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add_alarm),
        label: const Text('Naya reminder'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                children: [
                  const Text(
                    'Yeh reminders app ke andar due date ke mutabiq nazar aayenge. Phone notification ke liye alag notification service abhi baqi hai.',
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _count('Baqi kaam', pending.length)),
                      const SizedBox(width: 8),
                      Expanded(child: _count('Mukammal', done.length)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Aane wale aur overdue kaam',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                  if (pending.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Koi pending reminder nahi.'),
                      ),
                    ),
                  for (final task in pending) _taskCard(task, now),
                  const SizedBox(height: 14),
                  const Text(
                    'Mukammal kaam',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                  if (done.isEmpty)
                    const Text('Abhi koi task complete mark nahi hua.'),
                  for (final task in done) _taskCard(task, now),
                ],
              ),
            ),
    );
  }

  Widget _count(String label, int value) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Text(
            '$value',
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          Text(label),
        ],
      ),
    ),
  );
  Widget _taskCard(Map<String, Object?> task, DateTime now) {
    final due = DateTime.parse(task['due_at'] as String).toLocal();
    final status = task['status'] as String;
    final overdue = status == 'pending' && due.isBefore(now);
    final crop = task['crop_name'] as String?;
    final plot = task['plot_name'] as String?;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          child: Icon(_taskIcon(task['task_type'] as String)),
        ),
        title: Text(
          task['title'] as String,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${task['task_type']} · ${due.toString().substring(0, 16)}${crop == null ? '' : ' · $crop'}${plot == null ? '' : ' / $plot'}${(task['notes'] as String).isEmpty ? '' : '\n${task['notes']}'}',
          style: TextStyle(color: overdue ? Colors.red.shade700 : null),
        ),
        isThreeLine: true,
        trailing: status == 'pending'
            ? PopupMenuButton<String>(
                onSelected: (v) => _status(task, v),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'done', child: Text('Mukammal')),
                  PopupMenuItem(value: 'cancelled', child: Text('Cancel')),
                ],
              )
            : Chip(label: Text(status == 'done' ? 'Done' : 'Cancelled')),
      ),
    );
  }

  IconData _taskIcon(String type) => switch (type) {
    'Irrigation' => Icons.water_drop_outlined,
    'Fertilizer' => Icons.compost,
    'Spray' => Icons.sanitizer,
    'Weeding' => Icons.grass,
    'Harvest' => Icons.agriculture,
    _ => Icons.task_alt,
  };
}

class _FarmTaskEntry extends StatefulWidget {
  const _FarmTaskEntry({required this.workspaceId});
  final String workspaceId;
  @override
  State<_FarmTaskEntry> createState() => _FarmTaskEntryState();
}

class _FarmTaskEntryState extends State<_FarmTaskEntry> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _notes = TextEditingController();
  List<CropSeason> _crops = [];
  String _type = 'Irrigation', _cropId = '';
  DateTime _due = DateTime.now().add(const Duration(days: 1));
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
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime.now().subtract(const Duration(days: 3650)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (date == null || !mounted) return;
    setState(
      () => _due = DateTime(
        date.year,
        date.month,
        date.day,
        _due.hour,
        _due.minute,
      ),
    );
  }

  Future<void> _chooseTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_due),
    );
    if (time == null || !mounted) return;
    setState(
      () => _due = DateTime(
        _due.year,
        _due.month,
        _due.day,
        time.hour,
        time.minute,
      ),
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await PaddyLocalStore.instance.addFarmTask(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        workspaceId: widget.workspaceId,
        cropSeasonId: _cropId,
        title: _title.text,
        taskType: _type,
        dueAt: _due,
        notes: _notes.text,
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
    appBar: AppBar(title: const Text('Naya crop reminder')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(
              labelText: 'Kaam ka naam',
              hintText: 'Misal: Aaj pani lagana hai',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Kaam ka naam likhein' : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: const InputDecoration(
              labelText: 'Kaam ki qisam',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'Irrigation',
                child: Text('Aabpashi / pani'),
              ),
              DropdownMenuItem(value: 'Fertilizer', child: Text('Khaad')),
              DropdownMenuItem(value: 'Spray', child: Text('Spray')),
              DropdownMenuItem(value: 'Weeding', child: Text('Godi / weeds')),
              DropdownMenuItem(value: 'Harvest', child: Text('Katai')),
              DropdownMenuItem(value: 'Other', child: Text('Doosra')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _type = v);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _cropId,
            decoration: const InputDecoration(
              labelText: 'Fasal (optional)',
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('General reminder'),
              ),
              ..._crops.map(
                (c) => DropdownMenuItem(
                  value: c.id,
                  child: Text('${c.crop} · ${c.plotName}'),
                ),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _cropId = v);
            },
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.calendar_month),
              title: const Text('Due date'),
              subtitle: Text(
                '${_due.year}-${_due.month.toString().padLeft(2, '0')}-${_due.day.toString().padLeft(2, '0')}',
              ),
              onTap: _chooseDate,
              trailing: const Icon(Icons.edit_calendar),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.access_time),
              title: const Text('Time'),
              subtitle: Text(TimeOfDay.fromDateTime(_due).format(context)),
              onTap: _chooseTime,
              trailing: const Icon(Icons.schedule),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notes,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
              border: OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(
              _saving ? 'Save ho raha hai...' : 'Reminder save karein',
            ),
          ),
        ],
      ),
    ),
  );
}
