import 'package:flutter/material.dart';

import '../../state/app_controller.dart';

/// Панель быстрого ввода с разбором естественного языка.
class QuickAddBar extends StatefulWidget {
  final AppController controller;
  final String? hint;

  const QuickAddBar({super.key, required this.controller, this.hint});

  @override
  State<QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends State<QuickAddBar> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    _ctrl.clear();
    await widget.controller.quickAdd(text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: TextField(
          controller: _ctrl,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: widget.hint ?? 'Новая задача: «отчёт завтра в 9:00 #работа»',
            filled: true,
            prefixIcon: const Icon(Icons.add),
            suffixIcon: IconButton(
              icon: const Icon(Icons.arrow_upward),
              onPressed: _submit,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }
}
