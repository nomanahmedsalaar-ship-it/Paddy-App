import 'package:flutter/material.dart';

import 'data/party_record.dart';
import 'data/party_repository.dart';
import 'data/purchase_record.dart';

class PartyRegisterPage extends StatefulWidget {
  const PartyRegisterPage({super.key, required this.repository});

  final PartyRepository repository;

  @override
  State<PartyRegisterPage> createState() => _PartyRegisterPageState();
}

class _PartyRegisterPageState extends State<PartyRegisterPage> {
  late Future<List<PartyRecord>> _parties;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _parties = widget.repository.listParties();

  Future<void> _addParty() async {
    final added = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddPartyPage(repository: widget.repository),
      ),
    );
    if (added == true && mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Party register / Khata')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addParty,
        icon: const Icon(Icons.person_add),
        label: const Text('Naya party'),
      ),
      body: FutureBuilder<List<PartyRecord>>(
        future: _parties,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Party register load nahi ho saka.'));
          }
          final parties = snapshot.data ?? [];
          if (parties.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'Abhi koi party mojood nahi. Naya party add karke uska khata shuru karein.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: parties.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final party = parties[index];
              return FutureBuilder<int>(
                future: widget.repository.getBalancePaisa(party.id!),
                builder: (context, balanceSnapshot) {
                  final balance = balanceSnapshot.data ?? 0;
                  final balanceText = balanceSnapshot.connectionState ==
                          ConnectionState.waiting
                      ? 'Hisab load ho raha hai'
                      : balance == 0
                          ? 'Hisab barabar'
                          : balance > 0
                              ? 'Lenay hain: PKR ${formatPaisa(balance)}'
                              : 'Denay hain: PKR ${formatPaisa(-balance)}';
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Text(party.name.isEmpty
                            ? '?'
                            : party.name.substring(0, 1).toUpperCase()),
                      ),
                      title: Text(party.name,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        '${party.category}${party.phone.isEmpty ? '' : ' • ${party.phone}'}\n$balanceText',
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PartyDetailPage(
                              party: party,
                              repository: widget.repository,
                            ),
                          ),
                        );
                        if (mounted) setState(_reload);
                      },
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class AddPartyPage extends StatefulWidget {
  const AddPartyPage({super.key, required this.repository});

  final PartyRepository repository;

  @override
  State<AddPartyPage> createState() => _AddPartyPageState();
}

class _AddPartyPageState extends State<AddPartyPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String _category = 'Both';
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.repository.addParty(
        name: _name.text,
        phone: _phone.text,
        category: _category,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Party save nahi ho saka. Dobara koshish karein.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Naya party')),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Party ka naam',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Naam zaroori hai'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Mobile number (ikhtiyari)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Party ki qisam',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Supplier', child: Text('Supplier')),
                  DropdownMenuItem(value: 'Customer', child: Text('Customer')),
                  DropdownMenuItem(value: 'Both', child: Text('Dono')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _category = value);
                },
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Save ho raha hai...' : 'Party save karein'),
              ),
            ],
          ),
        ),
      );
}

class PartyDetailPage extends StatefulWidget {
  const PartyDetailPage({
    super.key,
    required this.party,
    required this.repository,
  });

  final PartyRecord party;
  final PartyRepository repository;

  @override
  State<PartyDetailPage> createState() => _PartyDetailPageState();
}

class _PartyDetailPageState extends State<PartyDetailPage> {
  late Future<List<PartyLedgerEntry>> _entries;
  late Future<int> _balance;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _entries = widget.repository.listEntries(widget.party.id!);
    _balance = widget.repository.getBalancePaisa(widget.party.id!);
  }

  Future<void> _addEntry() async {
    final added = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PartyEntryPage(
          party: widget.party,
          repository: widget.repository,
        ),
      ),
    );
    if (added == true && mounted) setState(_reload);
  }

  Future<void> _correctEntry(PartyLedgerEntry entry) async {
    final current = await widget.repository.getEffectiveLedgerDeltaPaisa(entry.id!);
    if (!mounted) return;
    final amount = TextEditingController(text: formatPaisa(current.abs()));
    final reason = TextEditingController();
    bool partyOwesUs = current >= 0;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: const Text('Khata entry correction'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<bool>(
              initialValue: partyOwesUs,
              decoration: const InputDecoration(labelText: 'Hisaab ki qisam'),
              items: const [
                DropdownMenuItem(value: true, child: Text('Party se lenay hain')),
                DropdownMenuItem(value: false, child: Text('Party ko denay hain')),
              ],
              onChanged: (value) {
                if (value != null) updateDialog(() => partyOwesUs = value);
              },
            ),
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Correct amount (PKR)'),
            ),
            TextField(
              controller: reason,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Correction reason (required)'),
            ),
          ]),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save correction'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      try {
        await widget.repository.correctLedgerEntry(
          entryId: entry.id!,
          correctedAmount: amount.text,
          partyOwesUs: partyOwesUs,
          reason: reason.text,
        );
        if (mounted) setState(_reload);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Correction save nahi hui: $error')),
          );
        }
      }
    }
    amount.dispose();
    reason.dispose();
  }

  Future<void> _history(PartyLedgerEntry entry) async {
    final history = await widget.repository.correctionHistory(entry.id!);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Khata correction history'),
        content: SizedBox(
          width: double.maxFinite,
          child: history.isEmpty
              ? const Text('Is entry ki koi correction nahi hui.')
              : ListView(
                  shrinkWrap: true,
                  children: history.map((item) {
                    final previous = item['previous_value'] as int;
                    final corrected = item['corrected_value'] as int;
                    final previousDirection =
                        previous >= 0 ? 'Party se lenay' : 'Party ko denay';
                    final correctedDirection =
                        corrected >= 0 ? 'Party se lenay' : 'Party ko denay';
                    final reason = item['reason'] as String;
                    final createdAt = item['created_at'] as String;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'PKR ${formatPaisa(previous.abs())} → PKR ${formatPaisa(corrected.abs())}',
                      ),
                      subtitle: Text(
                        '$previousDirection → $correctedDirection\n$reason\n$createdAt',
                      ),
                    );
                  }).toList(),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.party.name)),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _addEntry,
          icon: const Icon(Icons.add),
          label: const Text('Nayi entry'),
        ),
        body: Column(
          children: [
            FutureBuilder<int>(
              future: _balance,
              builder: (context, snapshot) {
                final value = snapshot.data ?? 0;
                return Card(
                  margin: const EdgeInsets.all(16),
                  child: ListTile(
                    title: const Text('Mojooda balance'),
                    subtitle: Text(
                      snapshot.connectionState == ConnectionState.waiting
                          ? 'Load ho raha hai...'
                          : value == 0
                              ? 'Hisab barabar'
                              : value > 0
                                  ? 'Party se lenay hain'
                                  : 'Party ko denay hain',
                    ),
                    trailing: Text(
                      snapshot.connectionState == ConnectionState.waiting
                          ? '—'
                          : 'PKR ${formatPaisa(value.abs())}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                );
              },
            ),
            Expanded(
              child: FutureBuilder<List<PartyLedgerEntry>>(
                future: _entries,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return const Center(child: Text('Khata load nahi ho saka.'));
                  }
                  final entries = snapshot.data ?? [];
                  if (entries.isEmpty) {
                    return const Center(child: Text('Abhi koi entry nahi.'));
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      return Card(
                        child: ListTile(
                          title: Text(entry.description),
                          subtitle: Text(
                            entry.balanceDeltaPaisa > 0
                                ? 'Party se lenay hain'
                                : 'Party ko denay hain',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'PKR ${formatPaisa(entry.amountPaisa)}',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              if (entry.sourceType == 'manual')
                                PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'correct') _correctEntry(entry);
                                    if (value == 'history') _history(entry);
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(value: 'correct', child: Text('Correct Khata entry')),
                                    PopupMenuItem(value: 'history', child: Text('Correction history')),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      );
}

class PartyEntryPage extends StatefulWidget {
  const PartyEntryPage({
    super.key,
    required this.party,
    required this.repository,
  });

  final PartyRecord party;
  final PartyRepository repository;

  @override
  State<PartyEntryPage> createState() => _PartyEntryPageState();
}

class _PartyEntryPageState extends State<PartyEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _amount = TextEditingController();
  bool _partyOwesUs = true;
  bool _saving = false;

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.repository.addLedgerEntry(
        partyId: widget.party.id!,
        description: _description.text,
        amount: _amount.text,
        partyOwesUs: _partyOwesUs,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Entry save nahi ho saki. Dobara koshish karein.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Khata entry')),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                widget.party.name,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 18),
              DropdownButtonFormField<bool>(
                initialValue: _partyOwesUs,
                decoration: const InputDecoration(
                  labelText: 'Hisaab ki qisam',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: true,
                    child: Text('Party se raqam leni hai'),
                  ),
                  DropdownMenuItem(
                    value: false,
                    child: Text('Party ko raqam deni hai'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _partyOwesUs = value);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _description,
                decoration: const InputDecoration(
                  labelText: 'Tafseel (misal: udhar, payment, advance)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Tafseel zaroori hai'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Raqam (PKR)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final input = value?.trim() ?? '';
                  if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(input)) {
                    return 'Raqam 2 decimal tak likhein';
                  }
                  final amount = double.tryParse(input);
                  return amount == null || amount <= 0
                      ? 'Raqam zero se zyada honi chahiye'
                      : null;
                },
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Save ho raha hai...' : 'Khata mein save karein'),
              ),
            ],
          ),
        ),
      );
}
