import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';

class VoiceInputButton extends StatefulWidget {
  const VoiceInputButton({super.key, required this.controller});
  final TextEditingController controller;

  @override
  State<VoiceInputButton> createState() => _VoiceInputButtonState();
}

class _VoiceInputButtonState extends State<VoiceInputButton> {
  final SpeechToText _speech = SpeechToText();
  bool _available = false;
  bool _listening = false;

  Future<void> _toggle() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    _available = await _speech.initialize(
      onStatus: (status) {
        if (mounted) setState(() => _listening = status == 'listening');
      },
      onError: (error) {
        if (mounted) {
          setState(() => _listening = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Voice input nahi chala: ${error.errorMsg}'),
            ),
          );
        }
      },
    );
    if (!_available) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Is device par speech recognition available nahi.'),
          ),
        );
      return;
    }
    final locales = await _speech.locales();
    String? localeId;
    for (final preferred in ['ur_PK', 'ur-PK', 'en_PK', 'en-US']) {
      final match = locales.where((locale) => locale.localeId == preferred);
      if (match.isNotEmpty) {
        localeId = match.first.localeId;
        break;
      }
    }
    await _speech.listen(
      localeId: localeId,
      listenFor: const Duration(seconds: 25),
      pauseFor: const Duration(seconds: 3),
      onResult: (result) {
        if (result.recognizedWords.isNotEmpty) {
          widget.controller.value = TextEditingValue(
            text: result.recognizedWords,
            selection: TextSelection.collapsed(
              offset: result.recognizedWords.length,
            ),
          );
        }
      },
    );
    if (mounted) setState(() => _listening = true);
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: _listening ? 'Bolna band karein' : 'Bol kar likhein',
    onPressed: _toggle,
    icon: Icon(
      _listening ? Icons.mic : Icons.mic_none,
      color: _listening ? Theme.of(context).colorScheme.error : null,
    ),
  );
}
