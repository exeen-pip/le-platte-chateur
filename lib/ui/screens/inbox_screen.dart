import 'package:flutter/material.dart';

import '../../state/app_controller.dart';
import '../widgets/quick_add_bar.dart';
import '../widgets/task_tile.dart';
import 'today_screen.dart';

/// Экран «Входящие»: несортированные задачи без проекта и срока + поиск.
class InboxScreen extends StatefulWidget {
  final AppController controller;
  final void Function(int tabIndex)? onOpenTab;

  const InboxScreen({super.key, required this.controller, this.onOpenTab});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final tasks = query.isEmpty ? controller.inboxTasks : controller.searchTasks(query);
    final done = controller.doneTasks();
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          decoration: const InputDecoration(
            hintText: 'Поиск задач и тегов…',
            border: InputBorder.none,
          ),
          onChanged: (v) => setState(() => query = v),
        ),
        actions: [
          if (widget.onOpenTab != null)
            IconButton(
              tooltip: 'Сегодня',
              icon: const Icon(Icons.today_outlined),
              onPressed: () => widget.onOpenTab!(0),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: tasks.isEmpty && query.isEmpty
                ? const EmptyState(
                    icon: Icons.inbox_outlined,
                    title: 'Входящие пусты',
                    subtitle: 'Здесь живут задачи без проекта и срока. '
                        'Разберите их по проектам или назначьте день.',
                  )
                : ListView(
                    padding: const EdgeInsets.only(bottom: 96),
                    children: [
                      for (final t in tasks) TaskTile(task: t, controller: controller),
                      if (query.isEmpty && done.isNotEmpty)
                        ExpansionTile(
                          title: Text('Выполнено (${done.length})'),
                          children: [
                            for (final t in done)
                              TaskTile(task: t, controller: controller),
                          ],
                        ),
                    ],
                  ),
          ),
          QuickAddBar(
            controller: controller,
            hint: 'Новая задача во «Входящие»…',
          ),
        ],
      ),
    );
  }
}
