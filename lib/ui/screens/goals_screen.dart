import 'package:flutter/material.dart';

import '../../models/date_utils.dart';
import '../../models/goal.dart';
import '../../state/app_controller.dart';

/// Экран целей с прогрессом.
class GoalsScreen extends StatelessWidget {
  final AppController controller;

  const GoalsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final goals = controller.goals;
    return Scaffold(
      appBar: AppBar(title: const Text('Цели')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editGoal(context),
        child: const Icon(Icons.add),
      ),
      body: goals.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.emoji_events_outlined, size: 48),
                    SizedBox(height: 12),
                    Text('Пока нет целей'),
                    SizedBox(height: 6),
                    Text(
                      'Цель — это большой результат. Ставьте прогресс вручную '
                      'и следите за дедлайном.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: goals.length,
              itemBuilder: (context, i) {
                final goal = goals[i];
                final overdue = goal.dueDate != null &&
                    parseDateKey(goal.dueDate!).isBefore(DateTime.now()) &&
                    goal.progress < 100;
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    title: Text(goal.title),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (goal.description.isNotEmpty) Text(goal.description),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: goal.progress / 100,
                          minHeight: 6,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${goal.progress}%'
                          '${goal.dueDate == null ? '' : ' · до ${humanDate(parseDateKey(goal.dueDate!))}'}'
                          '${overdue ? ' · просрочена' : ''}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'edit') {
                          // ignore: use_build_context_synchronously
                          await _editGoal(context, goal: goal);
                        } else if (v == 'delete') {
                          await controller.deleteGoal(goal);
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'edit', child: Text('Изменить')),
                        PopupMenuItem(value: 'delete', child: Text('Удалить')),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _editGoal(BuildContext context, {Goal? goal}) async {
    final titleCtrl = TextEditingController(text: goal?.title ?? '');
    final descCtrl = TextEditingController(text: goal?.description ?? '');
    var progress = goal?.progress ?? 0;
    var due = goal?.dueDateTime;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(goal == null ? 'Новая цель' : 'Цель'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: goal == null,
                decoration: const InputDecoration(labelText: 'Название'),
              ),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(labelText: 'Описание'),
              ),
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: progress.toDouble(),
                      max: 100,
                      divisions: 20,
                      label: '$progress%',
                      onChanged: (v) => setState(() => progress = v.round()),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: due ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) setState(() => due = picked);
                    },
                    child: Text(due == null ? 'Дедлайн' : humanDate(due)),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    final title = titleCtrl.text.trim();
    if (saved == true && title.isNotEmpty) {
      final updated = (goal ??
              Goal(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                title: title,
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ))
          .copyWith(
        title: title,
        description: descCtrl.text.trim(),
        progress: progress,
        dueDate: due == null ? null : dateKey(due!),
        clearDueDate: due == null,
      );
      await controller.saveGoal(updated, isNew: goal == null);
    }
  }
}
