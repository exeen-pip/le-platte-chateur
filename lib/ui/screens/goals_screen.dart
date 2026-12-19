import 'package:flutter/material.dart';

import '../../models/date_utils.dart';
import '../../models/goal.dart';
import '../../state/app_controller.dart';
import '../widgets/task_tile.dart';

/// Экран целей: прогресс вручную или по привязанным задачам,
/// внутри цели можно держать задачи (как «большая задача с шагами»).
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
                      'Цель — это большой результат. Привяжи к ней задачи, и '
                      'прогресс будет расти сам по мере их выполнения.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: goals.length,
              itemBuilder: (context, i) =>
                  _GoalCard(goal: goals[i], controller: controller),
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

class _GoalCard extends StatefulWidget {
  final Goal goal;
  final AppController controller;

  const _GoalCard({required this.goal, required this.controller});

  @override
  State<_GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends State<_GoalCard> {
  bool _expanded = false;

  Goal get goal => widget.goal;
  AppController get controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tasks = controller.tasksForGoal(goal.id);
    final (done, total) = controller.goalTaskProgress(goal.id);
    final hasTasks = total > 0;
    final progress = hasTasks ? done / total : goal.progress / 100;
    final overdue = goal.dueDate != null &&
        parseDateKey(goal.dueDate!).isBefore(DateTime.now()) &&
        (hasTasks ? done < total : goal.progress < 100);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            title: Text(goal.title),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (goal.description.isNotEmpty) Text(goal.description),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: progress, minHeight: 6),
                const SizedBox(height: 6),
                Text(
                  hasTasks
                      ? '$done из $total задач'
                          '${goal.dueDate == null ? '' : ' · до ${humanDate(parseDateKey(goal.dueDate!))}'}'
                          '${overdue ? ' · просрочена' : ''}'
                      : '${goal.progress}%'
                          '${goal.dueDate == null ? '' : ' · до ${humanDate(parseDateKey(goal.dueDate!))}'}'
                          '${overdue ? ' · просрочена' : ''}',
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: theme.colorScheme.outline,
                ),
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'edit') {
                      // ignore: use_build_context_synchronously
                      await GoalsScreen(controller: controller)
                          ._editGoal(context, goal: goal);
                    } else if (v == 'delete') {
                      await controller.deleteGoal(goal);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Изменить')),
                    PopupMenuItem(value: 'delete', child: Text('Удалить')),
                  ],
                ),
              ],
            ),
            onTap: () => setState(() => _expanded = !_expanded),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final t in tasks)
                        TaskTile(task: t, controller: controller),
                      _AddGoalTaskRow(goalId: goal.id, controller: controller),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Строка «добавить задачу в цель».
class _AddGoalTaskRow extends StatefulWidget {
  final String goalId;
  final AppController controller;

  const _AddGoalTaskRow({
    required this.goalId,
    required this.controller,
  });

  @override
  State<_AddGoalTaskRow> createState() => _AddGoalTaskRowState();
}

class _AddGoalTaskRowState extends State<_AddGoalTaskRow> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _ctrl,
              decoration: const InputDecoration(
                hintText: 'Добавить задачу в цель…',
                border: InputBorder.none,
              ),
              onSubmitted: (_) => _add(),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'Добавить задачу',
            onPressed: _add,
          ),
        ],
      ),
    );
  }

  Future<void> _add() async {
    final title = _ctrl.text.trim();
    if (title.isEmpty) return;
    await widget.controller.addTask(title: title, goalId: widget.goalId);
    _ctrl.clear();
  }
}
