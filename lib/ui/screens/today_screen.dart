import 'package:flutter/material.dart';

import '../../state/app_controller.dart';
import '../widgets/quick_add_bar.dart';
import '../widgets/task_tile.dart';

/// Экран «Сегодня»: задачи со сроком на сегодня.
class TodayScreen extends StatelessWidget {
  final AppController controller;
  final void Function(int tabIndex)? onOpenTab;

  const TodayScreen({super.key, required this.controller, this.onOpenTab});

  @override
  Widget build(BuildContext context) {
    final tasks = controller.todayTasks;
    final done = tasks.where((t) => t.isDone).length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Сегодня'),
        actions: [
          if (onOpenTab != null)
            IconButton(
              tooltip: 'Входящие',
              icon: const Icon(Icons.inbox_outlined),
              onPressed: () => onOpenTab!(1),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              tasks.isEmpty
                  ? 'На сегодня ничего не запланировано'
                  : 'Выполнено $done из ${tasks.length}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          Expanded(
            child: tasks.isEmpty
                ? const EmptyState(
                    icon: Icons.wb_sunny_outlined,
                    title: 'Чистый день',
                    subtitle: 'Добавьте задачу ниже — можно сразу со сроком: '
                        '«купить хлеб завтра в 9:00»',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: tasks.length,
                    itemBuilder: (context, i) =>
                        TaskTile(task: tasks[i], controller: controller),
                  ),
          ),
          QuickAddBar(controller: controller),
        ],
      ),
    );
  }
}

/// Пустое состояние с подсказкой.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}
