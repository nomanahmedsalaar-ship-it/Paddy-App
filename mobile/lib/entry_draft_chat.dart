import 'package:flutter/material.dart';
import 'voice_input.dart';

class EntryDraftChatPage extends StatefulWidget {
  const EntryDraftChatPage({super.key, required this.entryType});
  final String entryType;
  @override
  State<EntryDraftChatPage> createState() => _EntryDraftChatPageState();
}

class _EntryDraftChatPageState extends State<EntryDraftChatPage> {
  final _input = TextEditingController();
  final _messages = <String>[];
  final _draft = <String, String>{};
  late final List<String> _requiredFields;
  String? _waitingFor;

  @override
  void initState() {
    super.initState();
    _requiredFields = widget.entryType == 'purchase'
        ? ['party', 'variety', 'quantity', 'unit', 'rate']
        : ['party', 'variety', 'quantity', 'unit', 'rate', 'paid'];
    _messages.add(widget.entryType == 'purchase'
        ? 'Kharid ki poori baat aik jumlay mein bol dein. Misal: Ali se 100 maund IRRI-6 3200 rupay rate par kharida.'
        : 'Farokht ki poori baat aik jumlay mein bol dein. Misal: Akram ko 50 maund IRRI-6 3500 rate par becha aur 20000 wasool kiye.');
  }

  @override
  void dispose() { _input.dispose(); super.dispose(); }

  void _extract(String sentence) {
    final text = sentence.replaceAll(RegExp(r'[,،]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    final lower = text.toLowerCase();
    final unitMatch = RegExp(r'\b(maund|mann|من|kg|kilo|kilogram|bora|bag|bags|بوری)\b', caseSensitive: false).firstMatch(lower);
    if (unitMatch != null) {
      final raw = unitMatch.group(1)!.toLowerCase();
      _draft['unit'] = (raw == 'kg' || raw == 'kilo' || raw == 'kilogram') ? 'Kg'
          : (raw == 'bora' || raw == 'bag' || raw == 'bags' || raw == 'بوری') ? 'Bora' : 'Maund';
    }
    final qty = RegExp(r'(\d+(?:\.\d+)?)\s*(?:maund|mann|من|kg|kilo|kilogram|bora|bag|bags|بوری)', caseSensitive: false).firstMatch(text);
    if (qty != null) _draft['quantity'] = qty.group(1)!;
    final variety = RegExp(r'\b(IRRI\s*[- ]?\s*\d+|KSK\s*[- ]?\s*\d+|Super\s*Basmati|Basmati|Hybrid)\b', caseSensitive: false).firstMatch(text);
    if (variety != null) _draft['variety'] = variety.group(1)!.replaceAll(RegExp(r'\s+'), ' ').trim();
    final rate = RegExp(r'(?:rate|bhav|bha[oau]|rupay|rupees|rs)\s*(?:par|per|ka)?\s*(\d+(?:\.\d+)?)', caseSensitive: false).firstMatch(text)
        ?? RegExp(r'(\d+(?:\.\d+)?)\s*(?:rupay|rupees|rs)\s*(?:rate|per|par)', caseSensitive: false).firstMatch(text);
    if (rate != null) _draft['rate'] = rate.group(1)!;
    if (widget.entryType == 'sale') {
      final paid = RegExp(r'(?:wasool|mila|paid|advance|jama)\\s*(?:kiye|ki|hua|huay|rs|rupay)?\\s*(\\d+(?:\\.\\d+)?)', caseSensitive: false).firstMatch(text)
          ?? RegExp(r'(\\d+(?:\\.\\d+)?)\\s*(?:wasool|mila|paid|advance|jama)', caseSensitive: false).firstMatch(text);
      if (paid != null) _draft['paid'] = paid.group(1)!;
    }
    final partyPattern = widget.entryType == 'purchase'
        ? RegExp(r'^(.+?)\s+(?:se|say)\b', caseSensitive: false)
        : RegExp(r'^(.+?)\s+(?:ko|kay)\b', caseSensitive: false);
    final party = partyPattern.firstMatch(text);
    if (party != null) _draft['party'] = party.group(1)!.trim();
  }

  String? get _nextMissing {
    for (final key in _requiredFields) {
      if ((_draft[key] ?? '').trim().isEmpty) return key;
    }
    return null;
  }

  String _label(String key) => switch (key) {
    'party' => widget.entryType == 'purchase' ? 'Supplier ka naam' : 'Customer ka naam',
    'variety' => 'Paddy variety',
    'quantity' => 'Quantity',
    'unit' => 'Unit (Maund, Kg ya Bora)',
    'rate' => 'Rate per unit (rupay)',
    'paid' => 'Abhi kitni payment mili? (rupay)',
    _ => key,
  };

  void _send() {
    final value = _input.text.trim();
    if (value.isEmpty) return;
    setState(() {
      _messages.add('Aap: $value');
      if (_waitingFor != null) {
        final key = _waitingFor!;
        if (key == 'unit') {
          final v = value.toLowerCase();
          _draft[key] = v.contains('kg') || v.contains('kilo') ? 'Kg'
              : v.contains('bora') || v.contains('bag') || v.contains('بوری') ? 'Bora' : 'Maund';
        } else {
          final match = RegExp(r'\d+(?:\.\d+)?').firstMatch(value);
          _draft[key] = key == 'party' || key == 'variety' ? value : (match?.group(0) ?? value);
        }
        _waitingFor = null;
      } else {
        _extract(value);
      }
      _input.clear();
      final missing = _nextMissing;
      if (missing == null) {
        _messages.add('Draft tayyar hai. Neeche details check karein; phir form mein bhej sakte hain.');
      } else {
        _waitingFor = missing;
        _messages.add('Mujhe \${_label(missing)} bhi bata dein.');
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Munshi — Entry Draft')),
    body: Column(children: [
      Expanded(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final message in _messages)
            Align(
              alignment: message.startsWith('Aap:') ? Alignment.centerRight : Alignment.centerLeft,
              child: Card(
                color: message.startsWith('Aap:') ? Theme.of(context).colorScheme.primaryContainer : null,
                child: Padding(padding: const EdgeInsets.all(12), child: Text(message)),
              ),
            ),
          if (_draft.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Ab tak samjhi hui details', style: TextStyle(fontWeight: FontWeight.bold)),
            for (final key in _requiredFields.where((k) => _draft.containsKey(k)))
              ListTile(dense: true, title: Text(_label(key)), trailing: Text(_draft[key]!)),
          ],
        ],
      )),
      SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(children: [
          Expanded(child: TextField(
            controller: _input, minLines: 1, maxLines: 3,
            decoration: const InputDecoration(hintText: 'Bol kar ya likh kar batayein', border: OutlineInputBorder()),
            onSubmitted: (_) => _send(),
          )),
          VoiceInputButton(controller: _input),
          IconButton(onPressed: _send, icon: const Icon(Icons.send)),
        ]),
      )),
      if (_nextMissing == null)
        SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: FilledButton.icon(
            onPressed: () => Navigator.pop(context, Map<String, String>.from(_draft)),
            icon: const Icon(Icons.assignment_turned_in),
            label: const Text('Details form mein bharein'),
          ),
        )),
    ]),
  );
}
