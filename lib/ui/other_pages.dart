import 'package:flutter/material.dart';

import '../app/controller.dart';

class AiPage extends StatefulWidget {
  const AiPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  final _question = TextEditingController();
  String _answer = '';
  bool _busy = false;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    if (_busy || _question.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final answer = await widget.controller.ai.ask(_question.text.trim());
    if (mounted) {
      setState(() {
        _answer = answer;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = widget.controller.ai.isAvailable;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _question,
          enabled: available,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(
              hintText: 'Contoh: barang apa yang paling laris?'),
        ),
        FilledButton(
          onPressed: available && !_busy ? _ask : null,
          child: Text(_busy ? 'Menganalisis...' : 'Tanya'),
        ),
        const SizedBox(height: 16),
        SelectableText(available
            ? _answer
            : 'Asisten AI aktif setelah Supabase dikonfigurasi.'),
      ],
    );
  }
}
