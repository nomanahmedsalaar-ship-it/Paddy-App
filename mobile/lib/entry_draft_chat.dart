import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'voice_input.dart';

class EntryDraftChatPage extends StatefulWidget {
  const EntryDraftChatPage({
    super.key,
    required this.entryType,
    required this.workspaceId,
  });
  final String entryType;
  final String workspaceId;

  @override
  State<EntryDraftChatPage> createState() => _EntryDraftChatPageState();
}

class _EntryDraftChatPageState extends State<EntryDraftChatPage> {
  static const _storage = FlutterSecureStorage();
  final _input = TextEditingController();
  final _messages = <Map<String, String>>[];
  final _draft = <String, String>{};
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _messages.add({
      'role': 'assistant',
      'content': widget.entryType == 'purchase'
          ? 'Kharid ki poori baat aik jumlay mein bol dein. Misal: Ali se 100 maund IRRI-6 3200 rupay rate par kharida.'
          : 'Farokht ki poori baat aik jumlay mein bol dein. Misal: Akram ko 50 maund IRRI-6 3500 rupay rate par becha aur 20000 wasool kiye.',
    });
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  String _label(String key) => switch (key) {
    'party' => widget.entryType == 'purchase' ? 'Supplier ka naam' : 'Customer ka naam',
    'variety' => 'Paddy variety',
    'quantity' => 'Quantity',
    'unit' => 'Unit',
    'rate' => 'Rate per unit (rupay)',
    'paid' => 'Wasool payment (rupay)',
    _ => key,
  };

  Future<void> _send() async {
    final value = _input.text.trim();
    if (value.isEmpty || _sending) return;
    setState(() {
      _messages.add({'role': 'user', 'content': value});
      _input.clear();
      _sending = true;
    });
    try {
      final token = await _storage.read(key: 'paddy_session_token');
      final server = await _storage.read(key: 'paddy_api_base_url');
      if (token == null || server == null) {
        throw StateError('Pehle Google account se sign in karein.');
      }
      final history = _messages.length > 16 ? _messages.sublist(_messages.length - 16) : _messages;
      final response = await http.post(
        Uri.parse(server).resolve('/munshi/entry-draft'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'entry_type': widget.entryType,
          'workspace_id': widget.workspaceId,
          'messages': history,
        }),
      ).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        final message = response.statusCode == 503
            ? 'Munshi AI server par configure nahi hai ya filhal available nahi. Admin ko AI provider setup karna hoga.'
            : 'Draft conversation complete nahi hui (' + response.statusCode.toString() + ').';
        throw StateError(message);
      }
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      final fields = result['fields'] as Map<String, dynamic>? ?? {};
      final nextDraft = <String, String>{};
      for (final key in ['party', 'variety', 'quantity', 'unit', 'rate', 'paid']) {
        final field = fields[key];
        if (field != null && field.toString().trim().isNotEmpty) {
          nextDraft[key] = field.toString();
        }
      }
      if (!mounted) return;
      setState(() {
        _draft..clear()..addAll(nextDraft);
        _messages.add({
          'role': 'assistant',
          'content': result['reply']?.toString() ?? 'Details update ho gayi hain. Mazeed maloomat bata dein.',
        });
        if (result['ready'] == true) {
          _messages.add({
            'role': 'assistant',
            'content': 'Draft tayyar hai. Details check karein; abhi kuch save nahi hua.',
          });
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add({
          'role': 'assistant',
          'content': error.toString().replaceFirst('Bad state: ', ''),
        });
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  bool get _ready {
    final required = ['party', 'variety', 'quantity', 'unit', 'rate'];
    if (widget.entryType == 'sale') required.add('paid');
    return required.every((key) => (_draft[key] ?? '').trim().isNotEmpty);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Munshi — AI Entry Draft')),
    body: Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Privacy: AI draft ke liye aapki boli hui / likhi hui entry configured AI provider ko bheji jayegi. Sirf tab use karein jab workspace admin ne provider enable kiya ho.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
              for (final message in _messages)
                Align(
                  alignment: message['role'] == 'user' ? Alignment.centerRight : Alignment.centerLeft,
                  child: Card(
                    color: message['role'] == 'user'
                        ? Theme.of(context).colorScheme.primaryContainer
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(message['content'] ?? ''),
                    ),
                  ),
                ),
              if (_draft.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text('Ab tak samjhi hui details', style: TextStyle(fontWeight: FontWeight.bold)),
                for (final entry in _draft.entries)
                  ListTile(dense: true, title: Text(_label(entry.key)), trailing: Text(entry.value)),
              ],
              if (_sending)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Bol kar ya likh kar batayein',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                VoiceInputButton(controller: _input),
                IconButton(onPressed: _sending ? null : _send, icon: const Icon(Icons.send)),
              ],
            ),
          ),
        ),
        if (_ready)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(context, Map<String, String>.from(_draft)),
                icon: const Icon(Icons.assignment_turned_in),
                label: const Text('Details form mein bharein'),
              ),
            ),
          ),
      ],
    ),
  );
}
