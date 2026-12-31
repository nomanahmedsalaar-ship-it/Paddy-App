import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:llamadart/llamadart.dart';
import 'package:path_provider/path_provider.dart';

/// On-device Munshi inference. It never downloads a model or contacts a server.
class LocalMunshiAi {
  LocalMunshiAi._();

  static final LocalMunshiAi instance = LocalMunshiAi._();
  static const modelFileName = 'Qwen3-0.6B-Q4_K_M.gguf';
  static const modelSha256 = 'b0638f08417a2d3c8652760462eb5407c6e30173cf9608ad0820757a281eea0e';
  static const minimumModelBytes = 300 * 1024 * 1024;

  LlamaEngine? _engine;
  Future<void>? _loading;

  Future<String> get modelPath async {
    final directory = await getApplicationSupportDirectory();
    return '${directory.path}/models/$modelFileName';
  }

  Future<bool> get isModelInstalled async {
    final file = File(await modelPath);
    if (!await file.exists()) return false;
    return await file.length() >= minimumModelBytes;
  }

  Future<void> load() async {
    if (_engine != null) return;
    final activeLoad = _loading;
    if (activeLoad != null) {
      await activeLoad;
      return;
    }

    final completer = _loadEngine();
    _loading = completer;
    try {
      await completer;
    } finally {
      _loading = null;
    }
  }

  Future<void> _loadEngine() async {
    final path = await modelPath;
    final file = File(path);
    if (!await _isValidModel(file)) {
      await _extractBundledModel(file);
    }
    if (!await _isValidModel(file)) {
      throw StateError('Bundled offline AI model missing ya incomplete hai.');
    }

    _engine = await LlamaEngine.load(
      LlamaModel(ModelSource.path(path)),
    );
  }

  Future<bool> _isValidModel(File file) async {
    if (!await file.exists() || await file.length() < minimumModelBytes) {
      return false;
    }
    final digest = AccumulatorSink<Digest>();
    final input = sha256.startChunkedConversion(digest);
    await for (final chunk in file.openRead()) {
      input.add(chunk);
    }
    input.close();
    return digest.events.single.toString() == modelSha256;
  }

  Future<void> _extractBundledModel(File destination) async {
    ByteData data;
    try {
      data = await rootBundle.load('assets/models/$modelFileName');
    } on FlutterError {
      throw StateError(
        'Offline AI model app package mein shamil nahi. '
        'Internet ke baghair AI chalane ke liye model installer mein bundle hona zaroori hai.',
      );
    }
    if (data.lengthInBytes < minimumModelBytes) {
      throw StateError('Bundled offline AI model file mukammal nahi.');
    }
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    if (sha256.convert(bytes).toString() != modelSha256) {
      throw StateError('Bundled offline AI model ki verification fail ho gayi.');
    }
    await destination.parent.create(recursive: true);
    await destination.writeAsBytes(bytes, flush: true);
  }

  Future<Map<String, dynamic>> createEntryDraft({
    required String entryType,
    required List<Map<String, String>> messages,
  }) async {
    if (entryType != 'purchase' && entryType != 'sale') {
      throw ArgumentError.value(entryType, 'entryType');
    }
    await load();
    final prompt = _buildPrompt(entryType, messages);
    final response = await _engine!.create(
      [
        LlamaChatMessage.fromText(
          role: LlamaChatRole.user,
          text: prompt,
        ),
      ],
      params: const GenerationParams(
        maxTokens: 256,
        temp: 0.1,
      ),
    ).text();

    final decoded = _decodeJson(response);
    final rawFields = decoded['fields'];
    final fields = <String, String>{};
    if (rawFields is Map) {
      for (final key in ['party', 'variety', 'quantity', 'unit', 'rate', 'paid']) {
        final value = rawFields[key];
        if (value == null) continue;
        final text = value.toString().trim();
        if (text.isNotEmpty && text.length <= 120) fields[key] = text;
      }
    }

    const units = {'Maund', 'Kg', 'Bora'};
    if (fields['unit'] != null && !units.contains(fields['unit'])) {
      fields.remove('unit');
    }
    for (final key in ['quantity', 'rate', 'paid']) {
      final value = fields[key];
      if (value != null) {
        final number = double.tryParse(value.replaceAll(',', ''));
        if (number == null || !number.isFinite || number < 0) {
          fields.remove(key);
        } else {
          fields[key] = number.toString();
        }
      }
    }
    if (fields['quantity'] == '0') fields.remove('quantity');

    final required = ['party', 'variety', 'quantity', 'unit', 'rate'];
    if (entryType == 'sale') required.add('paid');
    final missing = required.where((key) => !fields.containsKey(key)).toList();

    return {
      'fields': fields,
      'missing': missing,
      'ready': missing.isEmpty,
      'reply': _safeReply(decoded['reply'], missing),
      'saved': false,
    };
  }

  String _buildPrompt(String entryType, List<Map<String, String>> messages) {
    final kind = entryType == 'purchase' ? 'paddy purchase' : 'paddy sale';
    final conversation = messages
        .where((message) => message['role'] == 'user' || message['role'] == 'assistant')
        .map((message) => '${message['role']}: ${message['content'] ?? ''}')
        .join('\n');
    return '''
You are Digital Munshi inside an offline-first Pakistan paddy accounting app.
Understand Urdu, Roman Urdu and English. Extract only facts the user actually said.
Task: create a $kind draft. Never guess names, quantities, rates, units or payments.
Return exactly one JSON object, no markdown:
{"reply":"short Roman Urdu response","fields":{"party":"","variety":"","quantity":"","unit":"","rate":"","paid":""}}
Rules:
- party is supplier for purchase and customer for sale.
- unit must be exactly Maund, Kg, or Bora. Do not convert units.
- quantity must be positive. rate and paid must be non-negative numbers.
- purchase does not require paid. Sale requires paid; if user did not say amount received, ask.
- Keep unknown fields as empty strings. Ask only for the most important missing detail.
- Do not claim anything was saved. The user alone confirms and saves.
Conversation:
$conversation
''';
  }

  Map<String, dynamic> _decodeJson(String response) {
    final start = response.indexOf('{');
    final end = response.lastIndexOf('}');
    if (start < 0 || end <= start) {
      throw const FormatException('Munshi AI ne durust draft format nahi diya. Dobara batayein.');
    }
    final value = jsonDecode(response.substring(start, end + 1));
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Munshi AI ka jawab samajh nahi aya.');
    }
    return value;
  }

  String _safeReply(dynamic value, List<String> missing) {
    if (value is String && value.trim().isNotEmpty && value.length <= 240) {
      return value.trim();
    }
    if (missing.isEmpty) return 'Draft tayyar hai. Details check karein; abhi save nahi hua.';
    return 'Mazeed tafseel chahiye: ${missing.first}.';
  }

  Future<void> dispose() async {
    final engine = _engine;
    _engine = null;
    await engine?.dispose();
  }
}
