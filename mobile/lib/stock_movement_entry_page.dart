import 'package:flutter/material.dart';

import 'data/stock_movement_repository.dart';

class StockMovementEntryPage extends StatefulWidget {
  const StockMovementEntryPage({super.key, required this.repository});

  final StockMovementRepository repository;

  @override
  State<StockMovementEntryPage> createState() => _StockMovementEntryPageState();
}

class _StockMovementEntryPageState extends State<StockMovementEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _variety = TextEditingController();
  final _quantity = TextEditingController();
  final _reason = TextEditingController();
  String _unit = 'Maund';
  String _type = 'Opening';
  bool _saving = false;

  @override
  void dispose() {
    _variety.dispose();
    _quantity.dispose();
    _reason.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Yeh maloomat zaroori hai' : null;

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.repository.addMovement(
        variety: _variety.text,
        unit: _unit,
        movementType: _type,
        quantity: _quantity.text,
        reason: _reason.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stock entry save nahi hui. Dobara check karein.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Opening / Stock Adjustment')),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Stock ki quantity aur wajah record karein.',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 18),
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(
                  labelText: 'Entry ki qisam',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Opening', child: Text('Opening stock')),
                  DropdownMenuItem(value: 'Increase', child: Text('Stock barhana')),
                  DropdownMenuItem(value: 'Decrease', child: Text('Stock kam karna')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _type = value);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _variety,
                decoration: const InputDecoration(
                  labelText: 'Paddy variety',
                  border: OutlineInputBorder(),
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
                  DropdownMenuItem(value: 'Kg', child: Text('Kg')),
                  DropdownMenuItem(value: 'Bora', child: Text('Bora')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _unit = value);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _quantity,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Quantity (3 decimal tak)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (_required(value) != null) return _required(value);
                  final parsed = double.tryParse(value!.trim());
                  if (parsed == null || !parsed.isFinite || parsed <= 0 ||
                      !RegExp(r'^\d+(?:\.\d{1,3})?$').hasMatch(value.trim())) {
                    return 'Sahi positive quantity likhein';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _reason,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Wajah / Note (zaroori)',
                  border: OutlineInputBorder(),
                ),
                validator: _required,
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save),
                label: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(_saving ? 'Save ho raha hai...' : 'Stock entry save karein'),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Entry history mein rahegi. Ghalti ko chupke se overwrite karne ke bajaye alag adjustment entry banayein.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
            ],
          ),
        ),
      );
}
).hasMatch(value.trim())) {
                    return 'Sahi positive quantity likhein';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _reason,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Wajah / Note (zaroori)',
                  border: OutlineInputBorder(),
                ),
                validator: _required,
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save),
                label: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(_saving ? 'Save ho raha hai...' : 'Stock entry save karein'),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Entry history mein rahegi. Ghalti ko chupke se overwrite karne ke bajaye alag adjustment entry banayein.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
            ],
          ),
        ),
      );
}
