import 'package:flutter/material.dart';

import '../../models/date_utils.dart';
import '../../models/habit.dart';
import '../../services/streak_engine.dart';
import '../../state/app_controller.dart';
import '../app.dart';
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
    final visibleTasks =
        controller.showCompleted ? tasks : tasks.where((t) => !t.isDone).toList();
    final todayHabits = controller.habitsToday;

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
            child: tasks.isEmpty && todayHabits.isEmpty
                ? const EmptyState(
                    icon: Icons.wb_sunny_outlined,
                    title: 'Чистый день',
                    subtitle: 'Добавьте задачу ниже — можно сразу со сроком: '
                        '«купить хлеб завтра в 9:00»',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: visibleTasks.length + (todayHabits.isEmpty ? 0 : 1),
                    itemBuilder: (context, i) {
                      if (i < visibleTasks.length) {
                        return TaskTile(
                            task: visibleTasks[i], controller: controller);
                      }
                      return _TodayHabitsSection(habits: todayHabits);
                    },
                  ),
          ),
          QuickAddBar(controller: controller),
        ],
      ),
    );
  }
}

/// Блок «Привычки на сегодня» внизу списка задач.
class _TodayHabitsSection extends StatelessWidget {
  final List<Habit> habits;

  const _TodayHabitsSection({required this.habits});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = AppInheritedController.of(context);
    final todayKey = dateKey(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(
            'Привычки',
            style: theme.textTheme.titleSmall
                ?.copyWith(color: theme.colorScheme.primary),
          ),
        ),
        for (final habit in habits)
          Builder(builder: (context) {
            final doneToday = controller.isHabitDoneOn(habit, todayKey);
            final count = controller.habitCountOn(habit, todayKey);
            final streak = StreakEngine.currentStreak(
                habit, controller.habitDoneKeys(habit), DateTime.now());
            return ListTile(
              leading: Checkbox(
                value: doneToday,
                onChanged: (_) => controller.toggleHabit(habit, todayKey),
              ),
              title: Text(
                '${habit.emoji} ${habit.name}',
                style: TextStyle(
                  decoration: doneToday ? TextDecoration.lineThrough : null,
                  color: doneToday ? theme.colorScheme.outline : null,
                ),
              ),
              subtitle: streak > 0 ? Text('серия: $streak') : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (habit.timesPerDay > 1)
                    Text(
                      '$count/${habit.timesPerDay}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: doneToday
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outline,
                      ),
                    ),
                  if (streak > 0)
                    const Icon(
                      Icons.local_fire_department,
                      size: 18,
                      color: Colors.deepOrange,
                    ),
                ],
              ),
              onTap: () => controller.toggleHabit(habit, todayKey),
            );
          }),
      ],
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
