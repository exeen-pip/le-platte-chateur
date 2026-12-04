import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_controller.dart';

/// Панель быстрого ввода с разбором естественного языка.
/// Над полем — чипы подсказок тегов (использованы >= 3 раз;
/// долгий тап или крестик скрывает тег из подсказок).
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

  void _appendTag(String tag) {
    final text = _ctrl.text;
    final needsSpace = text.isNotEmpty && !text.endsWith(' ');
    _ctrl.text = '$text${needsSpace ? ' ' : ''}#$tag ';
    _ctrl.selection = TextSelection.fromPosition(
      TextPosition(offset: _ctrl.text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                final suggestions = widget.controller.tagSuggestions;
                if (suggestions.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final tag in suggestions)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: InputChip(
                              label: Text('#$tag'),
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _appendTag(tag),
                              onDeleted: () {
                                HapticFeedback.selectionClick();
                                unawaited(
                                    widget.controller.hideTagSuggestion(tag));
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            TextField(
              controller: _ctrl,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: widget.hint ??
                    'Новая задача: «отчёт завтра в 9:00 #работа»',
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
          ],
        ),
      ),
    );
  }
}
