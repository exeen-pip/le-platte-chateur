import 'package:flutter/material.dart';

import '../../models/date_utils.dart';
import '../../models/task.dart';
import '../../state/app_controller.dart';
import 'task_edit_sheet.dart';

/// Строка задачи: чекбокс, название, чипы срока/тегов/приоритета.
class TaskTile extends StatelessWidget {
  final Task task;
  final AppController controller;

  const TaskTile({super.key, required this.task, required this.controller});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final project = task.projectId == null
        ? null
        : controller.data.projects[task.projectId];
    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: theme.colorScheme.errorContainer,
        child: Icon(Icons.delete_outline, color: theme.colorScheme.onErrorContainer),
      ),
      onDismissed: (_) => controller.deleteTask(task),
      child: ListTile(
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
        trailing: _trailing(context, project),
        onTap: () => showTaskEditSheet(context, task: task, controller: controller),
      ),
    );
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
      return Text(
        label,
        style:
            overdue ? TextStyle(color: theme.colorScheme.error) : null,
      );
    }
    if (task.tags.isNotEmpty) {
      parts.add(task.tags.map((t) => '#$t').join(' '));
    }
    if (task.recurrence != null) {
      parts.add(task.recurrence!.describe());
    }
    if (parts.isEmpty) return null;
    return Text(parts.join(' · '));
  }

  Widget? _trailing(BuildContext context, dynamic project) {
    final icons = <Widget>[];
    switch (task.priority) {
      case TaskPriority.high:
        icons.add(Icon(Icons.priority_high,
            color: Theme.of(context).colorScheme.error, size: 18));
      case TaskPriority.medium:
        icons.add(const Icon(Icons.remove, color: Colors.orange, size: 18));
      case TaskPriority.low:
        icons.add(const Icon(Icons.arrow_downward, color: Colors.blueGrey, size: 18));
      case TaskPriority.none:
        break;
    }
    if (project != null) {
      icons.add(Text('${project.emoji}', style: const TextStyle(fontSize: 16)));
    }
    if (icons.isEmpty) return null;
    return Row(mainAxisSize: MainAxisSize.min, children: icons);
  }
}
