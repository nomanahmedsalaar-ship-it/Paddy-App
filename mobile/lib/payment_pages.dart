import 'package:flutter/material.dart';

import 'data/party_record.dart';
import 'data/party_repository.dart';
import 'data/payment_record.dart';
import 'data/payment_repository.dart';
import 'data/purchase_record.dart';

class PaymentRegisterPage extends StatefulWidget {
  const PaymentRegisterPage({super.key, required this.repository});

  final PaymentRepository repository;

  @override
  State<PaymentRegisterPage> createState() => _PaymentRegisterPageState();
}

class _PaymentRegisterPageState extends State<PaymentRegisterPage> {
  late Future<List<PaymentRecord>> _payments;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _payments = widget.repository.listPayments();

  Future<void> _correct(PaymentRecord payment) async {
    final amount = TextEditingController(
      text: formatPaisa(payment.currentAmountPaisa),
    );
    final reason = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Payment amount correction'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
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
    );
    if (saved == true) {
      try {
        await widget.repository.correctAmount(
          paymentId: payment.id!,
          correctedAmount: amount.text,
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

  Future<void> _history(PaymentRecord payment) async {
    final history = await widget.repository.correctionHistory(payment.id!);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Payment correction history'),
        content: SizedBox(
          width: double.maxFinite,
          child: history.isEmpty
              ? const Text('Is payment ki koi correction nahi hui.')
              : ListView(
                  shrinkWrap: true,
                  children: history.map((item) {
                    final previous = item['previous_value'] as int;
                    final corrected = item['corrected_value'] as int;
                    final reason = item['reason'] as String;
                    final createdAt = item['created_at'] as String;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'PKR ${formatPaisa(previous)} → PKR ${formatPaisa(corrected)}',
                      ),
                      subtitle: Text('$reason\n$createdAt'),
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
        appBar: AppBar(title: const Text('Payment / Receipt register')),
        body: FutureBuilder<List<PaymentRecord>>(
          future: _payments,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(child: Text('Payment register load nahi ho saka.'));
            }
            final records = snapshot.data ?? [];
            if (records.isEmpty) {
              return const Center(child: Text('Abhi koi payment ya receipt record nahi.'));
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: records.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = records[index];
                final directionLabel =
                    item.direction == 'Received' ? 'Wasool hui' : 'Ada ki';
                final correctionLabel = item.correctionCount == 0
                    ? ''
                    : '\n${item.correctionCount} correction(s)';
                return Card(
                  child: ListTile(
                    title: Text(item.partyName,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('$directionLabel • ${item.description}$correctionLabel'),
                    isThreeLine: item.correctionCount > 0,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'PKR ${formatPaisa(item.currentAmountPaisa)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'correct') _correct(item);
                            if (value == 'history') _history(item);
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'correct', child: Text('Correct payment amount')),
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
      );
}

class PaymentEntryPage extends StatefulWidget {
  const PaymentEntryPage({
    super.key,
    required this.repository,
    required this.partyRepository,
  });

  final PaymentRepository repository;
  final PartyRepository partyRepository;

  @override
  State<PaymentEntryPage> createState() => _PaymentEntryPageState();
}

class _PaymentEntryPageState extends State<PaymentEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  late Future<List<PartyRecord>> _partiesFuture;
  List<PartyRecord> _parties = [];
  int? _partyId;
  String _direction = 'Received';
  bool _saving = false;

  int? get _amountPaisa {
    final input = _amount.text.trim();
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(input)) return null;
    final parts = input.split('.');
    final rupees = int.tryParse(parts[0]);
    final paisa = int.tryParse((parts.length == 2 ? parts[1] : '').padRight(2, '0'));
    if (rupees == null || paisa == null) return null;
    return rupees * 100 + paisa;
  }

  @override
  void initState() {
    super.initState();
    _partiesFuture = widget.partyRepository.listParties();
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Yeh maloomat zaroori hai' : null;

  String? _validateAmount(String? value) {
    if (_amountPaisa == null || _amountPaisa! <= 0) {
      return 'Raqam zero se zyada aur 2 decimal tak likhein';
    }
    return null;
  }

  List<PartyRecord> get _eligibleParties => _parties.where((party) {
        if (_direction == 'Received') {
          return party.category == 'Customer' || party.category == 'Both';
        }
        return party.category == 'Supplier' || party.category == 'Both';
      }).toList(growable: false);

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving || _partyId == null) return;
    final party = _eligibleParties.firstWhere((item) => item.id == _partyId);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Payment ki tasdeeq'),
        content: Text(
          '${_direction == 'Received' ? 'Customer se wasool' : 'Supplier ko ada'}\n'
          'Party: ${party.name}\n'
          'Raqam: PKR ${formatPaisa(_amountPaisa!)}\n'
          'Wajah: ${_description.text.trim()}\n\n'
          'Tasdeeq par Khata ka balance bhi update hoga.',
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
    setState(() => _saving = true);
    try {
      await widget.repository.savePayment(
        partyId: party.id!,
        partyName: party.name,
        direction: _direction,
        amount: _amount.text,
        description: _description.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment aur Khata update save ho gaya.')),
      );
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment save nahi hui. Party aur direction check karein.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Nayi payment / receipt')),
        body: FutureBuilder<List<PartyRecord>>(
          future: _partiesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(child: Text('Party list load nahi ho saki.'));
            }
            _parties = snapshot.data ?? [];
            final eligible = _eligibleParties;
            if (eligible.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _direction == 'Received'
                        ? 'Wasooli ke liye Customer ya Both category ki party add karein.'
                        : 'Payment ke liye Supplier ya Both category ki party add karein.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            if (!eligible.any((item) => item.id == _partyId)) {
              _partyId = eligible.first.id;
            }
            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  DropdownButtonFormField<String>(
                    value: _direction,
                    decoration: const InputDecoration(
                      labelText: 'Transaction type',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Received', child: Text('Customer se wasooli')),
                      DropdownMenuItem(value: 'Paid', child: Text('Supplier ko payment')),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() {
                        _direction = value;
                        _partyId = null;
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    value: _partyId,
                    decoration: const InputDecoration(
                      labelText: 'Party',
                      border: OutlineInputBorder(),
                    ),
                    items: eligible
                        .map((party) => DropdownMenuItem<int>(
                              value: party.id,
                              child: Text(party.name),
                            ))
                        .toList(),
                    onChanged: (value) => setState(() => _partyId = value),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Raqam (PKR)',
                      border: OutlineInputBorder(),
                    ),
                    validator: _validateAmount,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _description,
                    decoration: const InputDecoration(
                      labelText: 'Tafseel / Wajah',
                      border: OutlineInputBorder(),
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: ListTile(
                      title: const Text('Raqam'),
                      subtitle: Text(_amountPaisa == null
                          ? 'Raqam likhein'
                          : 'PKR ${formatPaisa(_amountPaisa!)}'),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Save ho raha hai...' : 'Tasdeeq aur save karein'),
                  ),
                ],
              ),
            );
          },
        ),
      );
}
