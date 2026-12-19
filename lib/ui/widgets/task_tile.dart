import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/date_utils.dart';
import '../../models/task.dart';
import '../../state/app_controller.dart';
import '../app.dart';
import 'task_edit_sheet.dart';

/// Строка задачи: чекбокс, название, чипы срока/тегов/приоритета,
/// свайп вправо — «сделано», свайп влево — меню действий,
/// раскрытие подзадач с прогрессом.
class TaskTile extends StatefulWidget {
  final Task task;
  final AppController controller;

  const TaskTile({super.key, required this.task, required this.controller});

  @override
  State<TaskTile> createState() => _TaskTileState();
}

class _TaskTileState extends State<TaskTile> {
  bool _expanded = false;

  Task get task => widget.task;
  AppController get controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final project =
        task.projectId == null ? null : controller.data.projects[task.projectId];
    final subtasks = controller.subtasksOf(task.id);
    final (doneSubs, totalSubs) = controller.subtaskProgress(task.id);

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.horizontal,
      background: _swipeBackground(theme, Alignment.centerLeft, Icons.check,
          theme.colorScheme.primaryContainer),
      secondaryBackground: _swipeBackground(theme, Alignment.centerRight,
          Icons.more_horiz, theme.colorScheme.secondaryContainer),
      confirmDismiss: (direction) async {
        unawaited(HapticFeedback.mediumImpact());
        if (direction == DismissDirection.startToEnd) {
          unawaited(controller.toggleDone(task));
          return false;
        }
        await _showSwipeMenu(context);
        return false;
      },
      child: Column(
        children: [
          ListTile(
            leading: Checkbox(
              value: task.isDone,
              onChanged: (_) => controller.toggleDone(task),
            ),
            title: Text(
              task.title,
              style: TextStyle(
                decoration: task.isDone ? TextDecoration.lineThrough : null,
                color: task.isDone ? theme.colorScheme.outline : null,
              ),
            ),
            subtitle: _subtitle(context),
            trailing: _trailing(context, project, doneSubs, totalSubs),
            onTap: () {
              if (subtasks.isNotEmpty) {
                setState(() => _expanded = !_expanded);
              } else {
                _openEdit(context);
              }
            },
            onLongPress: () => _openEdit(context),
          ),
          if (totalSubs > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(56, 0, 16, 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: doneSubs / totalSubs,
                  minHeight: 5,
                ),
              ),
            ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded && subtasks.isNotEmpty
                ? Column(
                    children: [
                      for (final sub in subtasks) _SubtaskTile(sub: sub),
                      _AddSubtaskRow(parentTask: task),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  void _openEdit(BuildContext context) {
    showTaskEditSheet(context, task: task, controller: controller);
  }

  Widget _swipeBackground(
      ThemeData theme, Alignment alignment, IconData icon, Color color) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      color: color,
      child:
          Icon(icon, color: theme.colorScheme.onPrimaryContainer, size: 26),
    );
  }

  Future<void> _showSwipeMenu(BuildContext context) async {
    final theme = Theme.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Изменить'),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            if (!task.isDone)
              ListTile(
                leading: const Icon(Icons.schedule),
                title: const Text('Перенести на завтра'),
                onTap: () => Navigator.pop(context, 'tomorrow'),
              ),
            ListTile(
              leading:
                  Icon(Icons.delete_outline, color: theme.colorScheme.error),
              title: Text('Удалить',
                  style: TextStyle(color: theme.colorScheme.error)),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || !context.mounted || action == null) return;
    switch (action) {
      case 'edit':
        _openEdit(context);
      case 'tomorrow':
        await controller.moveToTomorrow(task);
      case 'delete':
        await controller.deleteTask(task);
    }
  }

  Widget? _subtitle(BuildContext context) {
    final theme = Theme.of(context);
    final parts = <String>[];
    if (task.dueDate != null) {
      final dt = parseDateKey(task.dueDate!);
      final overdue = !task.isDone &&
          startOfDay(dt).isBefore(startOfDay(DateTime.now()));
      final time = task.remindAtMinute == null
          ? ''
          : ' ${(task.remindAtMinute! ~/ 60).toString().padLeft(2, '0')}:'
              '${(task.remindAtMinute! % 60).toString().padLeft(2, '0')}';
      final label = overdue
          ? 'просрочено: ${humanDate(dt)}$time'
          : '${humanDate(dt)}$time';
      parts.add(label);
    }
    if (task.tags.isNotEmpty) {
      parts.add(task.tags.map((t) => '#$t').join(' '));
    }
    if (task.recurrence != null) {
      parts.add(task.recurrence!.describe());
    }
    if (parts.isEmpty) return null;
    return Text(
      parts.join(' · '),
      style: parts.isNotEmpty && parts.first.startsWith('просрочено')
          ? TextStyle(color: theme.colorScheme.error)
          : null,
    );
  }

  Widget? _trailing(
      BuildContext context, dynamic project, int doneSubs, int totalSubs) {
    final theme = Theme.of(context);
    final icons = <Widget>[];
    switch (task.priority) {
      case TaskPriority.high:
        icons.add(Icon(Icons.priority_high,
            color: theme.colorScheme.error, size: 18));
      case TaskPriority.medium:
        icons.add(const Icon(Icons.remove, color: Colors.orange, size: 18));
      case TaskPriority.low:
        icons.add(
            const Icon(Icons.arrow_downward, color: Colors.blueGrey, size: 18));
      case TaskPriority.none:
        break;
    }
    if (project != null) {
      icons.add(Text('${project.emoji}', style: const TextStyle(fontSize: 16)));
    }
    if (totalSubs > 0) {
      icons.add(Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '$doneSubs/$totalSubs',
          style: theme.textTheme.labelSmall,
        ),
      ));
      icons.add(AnimatedRotation(
        turns: _expanded ? 0.25 : 0,
        duration: const Duration(milliseconds: 200),
        child: const Icon(Icons.chevron_right, size: 22),
      ));
    }
    if (icons.isEmpty) return null;
    return Row(mainAxisSize: MainAxisSize.min, children: icons);
  }
}

/// Компактная строка подзадачи.
class _SubtaskTile extends StatelessWidget {
  final Task sub;

  const _SubtaskTile({required this.sub});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = AppInheritedController.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 40, right: 16),
      leading: SizedBox(
        width: 36,
        height: 36,
        child: Checkbox(
          value: sub.isDone,
          onChanged: (_) => controller.toggleDone(sub),
        ),
      ),
      title: Text(
        sub.title,
        style: TextStyle(
          fontSize: 14,
          decoration: sub.isDone ? TextDecoration.lineThrough : null,
          color: sub.isDone ? theme.colorScheme.outline : null,
        ),
      ),
      onTap: () => showTaskEditSheet(context, task: sub, controller: controller),
    );
  }
}

/// Строка «+ подзадача» с вводом по тапу.
class _AddSubtaskRow extends StatefulWidget {
  final Task parentTask;

  const _AddSubtaskRow({required this.parentTask});

  @override
  State<_AddSubtaskRow> createState() => _AddSubtaskRowState();
}

class _AddSubtaskRowState extends State<_AddSubtaskRow> {
  Future<void> _add(BuildContext context) async {
    final ctrl = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Новая подзадача'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Например: написать конспект',
          ),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text('Добавить'),
          ),
        ],
      ),
    );
    final clean = title?.trim() ?? '';
    if (!context.mounted || clean.isEmpty) return;
    await AppInheritedController.of(context)
        .addSubtask(widget.parentTask, clean);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 40, right: 16),
      leading: Icon(Icons.add, color: theme.colorScheme.primary),
      title: Text(
        'Подзадача',
        style: TextStyle(color: theme.colorScheme.primary, fontSize: 14),
      ),
      onTap: () => _add(context),
    );
  }
}
