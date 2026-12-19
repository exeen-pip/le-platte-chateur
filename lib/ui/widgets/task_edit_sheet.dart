import 'package:flutter/material.dart';

import '../../models/date_utils.dart';
import '../../models/recurrence.dart';
import '../../models/task.dart';
import '../../state/app_controller.dart';

/// Нижний лист редактирования задачи.
Future<void> showTaskEditSheet(
  BuildContext context, {
  Task? task,
  required AppController controller,
  String? initialDueDate,
  String? projectId,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _TaskEditSheet(
        task: task,
        controller: controller,
        initialDueDate: initialDueDate,
        presetProjectId: projectId,
      ),
    ),
  );
}

class _TaskEditSheet extends StatefulWidget {
  final Task? task;
  final AppController controller;
  final String? initialDueDate;
  final String? presetProjectId;

  const _TaskEditSheet({
    required this.task,
    required this.controller,
    this.initialDueDate,
    this.presetProjectId,
  });

  @override
  State<_TaskEditSheet> createState() => _TaskEditSheetState();
}

class _TaskEditSheetState extends State<_TaskEditSheet> {
  late final TextEditingController titleCtrl =
      TextEditingController(text: widget.task?.title ?? '');
  late final TextEditingController notesCtrl =
      TextEditingController(text: widget.task?.notes ?? '');
  late DateTime? due = widget.task?.dueDateTime ??
      (widget.initialDueDate == null
          ? null
          : parseDateKey(widget.initialDueDate!));
  late int? remind = widget.task?.remindAtMinute;
  late TaskPriority priority = widget.task?.priority ?? TaskPriority.none;
  late Recurrence? recurrence = widget.task?.recurrence;
  late String? projectId =
      widget.task?.projectId ?? widget.presetProjectId;
  late String? goalId = widget.task?.goalId;
  late Set<String> tags = {...?widget.task?.tags};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: titleCtrl,
              autofocus: widget.task == null,
              decoration: const InputDecoration(
                labelText: 'Что нужно сделать?',
                border: InputBorder.none,
              ),
              style: theme.textTheme.titleMedium,
              onSubmitted: (_) => _save(context),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.event_outlined, size: 18),
                  label: Text(due == null ? 'Срок' : humanDate(due)),
                  onPressed: _pickDate,
                ),
                if (due != null)
                  ActionChip(
                    avatar: const Icon(Icons.alarm_outlined, size: 18),
                    label: Text(remind == null
                        ? 'Время'
                        : '${(remind! ~/ 60).toString().padLeft(2, '0')}:${(remind! % 60).toString().padLeft(2, '0')}'),
                    onPressed: _pickTime,
                  ),
                if (due != null)
                  ActionChip(
                    avatar: const Icon(Icons.repeat_outlined, size: 18),
                    label: Text(recurrence?.describe() ?? 'Повтор'),
                    onPressed: _pickRecurrence,
                  ),
                ActionChip(
                  avatar: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(_priorityName(priority)),
                  onPressed: _cyclePriority,
                ),
                ActionChip(
                  avatar: const Icon(Icons.sell_outlined, size: 18),
                  label: Text(tags.isEmpty ? 'Теги' : tags.map((t) => '#$t').join(' ')),
                  onPressed: _pickTags,
                ),
                ActionChip(
                  avatar: const Icon(Icons.folder_outlined, size: 18),
                  label: Text(_projectName()),
                  onPressed: _pickProject,
                ),
                ActionChip(
                  avatar: const Icon(Icons.emoji_events_outlined, size: 18),
                  label: Text(_goalName()),
                  onPressed: _pickGoal,
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesCtrl,
              maxLines: null,
              decoration: const InputDecoration(
                hintText: 'Заметки…',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.check),
              label: Text(widget.task == null ? 'Добавить' : 'Сохранить'),
              onPressed: () => _save(context),
            ),
          ],
        ),
      ),
    );
  }

  String _priorityName(TaskPriority p) {
    switch (p) {
      case TaskPriority.high:
        return '! важно';
      case TaskPriority.medium:
        return 'средний';
      case TaskPriority.low:
        return 'низкий';
      case TaskPriority.none:
        return 'приоритет';
    }
  }

  String _projectName() {
    if (projectId == null) return 'Без проекта';
    return widget.controller.data.projects[projectId]?.name ?? 'Без проекта';
  }

  String _goalName() {
    if (goalId == null) return 'Цель';
    return widget.controller.data.goals[goalId]?.title ?? 'Цель';
  }

  Future<void> _pickGoal() async {
    final goals = widget.controller.goals;
    final chosen = await showModalBottomSheet<String?>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Привязать к цели')),
            ListTile(
              leading: const Icon(Icons.block_outlined),
              title: const Text('Без цели'),
              onTap: () => Navigator.pop(context, ''),
            ),
            for (final g in goals)
              ListTile(
                leading: const Icon(Icons.emoji_events_outlined),
                title: Text(g.title),
                onTap: () => Navigator.pop(context, g.id),
              ),
          ],
        ),
      ),
    );
    if (chosen != null) {
      setState(() => goalId = chosen.isEmpty ? null : chosen);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: due ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => due = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
          DateTime(2000).add(Duration(minutes: remind ?? 540))),
    );
    if (picked != null) setState(() => remind = picked.hour * 60 + picked.minute);
  }

  Future<void> _pickRecurrence() async {
    final chosen = await showModalBottomSheet<Recurrence?>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Повторение')),
            for (final option in _recurrenceOptions)
              ListTile(
                title: Text(option.describe()),
                onTap: () => Navigator.pop(context, option),
              ),
            ListTile(
              leading: const Icon(Icons.not_interested),
              title: const Text('Без повтора'),
              onTap: () => Navigator.pop(context, null),
            ),
          ],
        ),
      ),
    );
    if (chosen == null) {
      setState(() => recurrence = null);
    } else {
      setState(() => recurrence = chosen);
    }
  }

  void _cyclePriority() {
    const order = [
      TaskPriority.none,
      TaskPriority.low,
      TaskPriority.medium,
      TaskPriority.high,
    ];
    final next = order[(order.indexOf(priority) + 1) % order.length];
    setState(() => priority = next);
  }

  Future<void> _pickTags() async {
    final ctrl = TextEditingController(text: tags.join(' '));
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Теги'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: '#работа #дом'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () {
              final set = <String>{
                for (final raw in ctrl.text.split(RegExp(r'[,\s]+')))
                  if (raw.trim().isNotEmpty)
                    raw.trim().replaceFirst('#', '').toLowerCase(),
              };
              Navigator.pop(context, set);
            },
            child: const Text('ОК'),
          ),
        ],
      ),
    );
    if (result != null) setState(() => tags = result);
  }

  Future<void> _pickProject() async {
    final projects = widget.controller.projects;
    final chosen = await showModalBottomSheet<String?>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Проект')),
            ListTile(
              leading: const Icon(Icons.inbox_outlined),
              title: const Text('Без проекта'),
              onTap: () => Navigator.pop(context, ''),
            ),
            for (final p in projects)
              ListTile(
                leading: Text(p.emoji, style: const TextStyle(fontSize: 20)),
                title: Text(p.name),
                onTap: () => Navigator.pop(context, p.id),
              ),
          ],
        ),
      ),
    );
    if (chosen != null) {
      setState(() => projectId = chosen.isEmpty ? null : chosen);
    }
  }

  Future<void> _save(BuildContext context) async {
    final title = titleCtrl.text.trim();
    if (title.isEmpty) return;
    final controller = widget.controller;
    final dueKey = due == null ? null : dateKey(due!);
    final recurrenceValue =
        due == null ? null : recurrence;
    if (widget.task == null) {
      await controller.addTask(
        title: title,
        notes: notesCtrl.text.trim(),
        dueDate: dueKey,
        remindAtMinute: remind,
        priority: priority,
        tags: tags,
        projectId: projectId,
        goalId: goalId,
        recurrence: recurrenceValue,
      );
    } else {
      await controller.updateTask(
        widget.task!.copyWith(
          title: title,
          notes: notesCtrl.text.trim(),
          dueDate: dueKey,
          clearDueDate: dueKey == null,
          remindAtMinute: remind,
          clearRemindAt: remind == null,
          priority: priority,
          tags: tags,
          projectId: projectId,
          clearProject: projectId == null,
          goalId: goalId,
          clearGoal: goalId == null,
          recurrence: recurrenceValue,
          clearRecurrence: recurrenceValue == null,
        ),
      );
    }
    if (context.mounted) Navigator.pop(context);
  }
}

const _recurrenceOptions = [
  Recurrence(freq: RecurrenceFreq.daily),
  Recurrence(freq: RecurrenceFreq.weekly),
  Recurrence(freq: RecurrenceFreq.weekly, weekdays: {1, 2, 3, 4, 5}),
  Recurrence(freq: RecurrenceFreq.weekly, weekdays: {6, 7}),
  Recurrence(freq: RecurrenceFreq.monthly),
  Recurrence(freq: RecurrenceFreq.yearly),
];
