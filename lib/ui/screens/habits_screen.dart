import 'package:flutter/material.dart';

import '../../models/date_utils.dart';
import '../../models/habit.dart';
import '../../services/streak_engine.dart';
import '../../state/app_controller.dart';

/// Экран привычек: серии, последние 7 дней, прогресс за 30 дней.
class HabitsScreen extends StatelessWidget {
  final AppController controller;

  const HabitsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final habits = controller.habits;
    return Scaffold(
      appBar: AppBar(title: const Text('Привычки')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editHabit(context),
        child: const Icon(Icons.add),
      ),
      body: habits.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.track_changes_outlined, size: 48),
                    SizedBox(height: 12),
                    Text('Пока нет привычек'),
                    SizedBox(height: 6),
                    Text(
                      'Добавьте привычку — например «читать 20 минут». '
                      'Серии растут, когда не пропускаете запланированные дни.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: habits.length,
              itemBuilder: (context, i) =>
                  _HabitCard(habit: habits[i], controller: controller),
            ),
    );
  }

  Future<void> _editHabit(BuildContext context, {Habit? habit}) async {
    final nameCtrl = TextEditingController(text: habit?.name ?? '');
    var emoji = habit?.emoji ?? '✅';
    var days = {...?habit?.weekdays};
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(habit == null ? 'Новая привычка' : 'Привычка'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  DropdownButton<String>(
                    value: emoji,
                    items: const [
                      DropdownMenuItem(value: '✅', child: Text('✅')),
                      DropdownMenuItem(value: '📚', child: Text('📚')),
                      DropdownMenuItem(value: '🏃', child: Text('🏃')),
                      DropdownMenuItem(value: '💧', child: Text('💧')),
                      DropdownMenuItem(value: '🧘', child: Text('🧘')),
                      DropdownMenuItem(value: '💪', child: Text('💪')),
                    ],
                    onChanged: (v) => setState(() => emoji = v ?? '✅'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: nameCtrl,
                      autofocus: habit == null,
                      decoration: const InputDecoration(labelText: 'Название'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Дни (пусто = каждый день):'),
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (var d = 1; d <= 7; d++)
                    FilterChip(
                      label: Text(weekdayShort[d - 1]),
                      selected: days.contains(d),
                      onSelected: (on) => setState(() {
                        if (on) {
                          days.add(d);
                        } else {
                          days.remove(d);
                        }
                      }),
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
    final name = nameCtrl.text.trim();
    if (saved == true && name.isNotEmpty) {
      if (habit == null) {
        await controller.saveHabit(
          Habit(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            name: name,
            emoji: emoji,
            weekdays: days,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
          isNew: true,
        );
      } else {
        await controller.saveHabit(
          habit.copyWith(name: name, emoji: emoji, weekdays: days),
        );
      }
    }
  }
}

class _HabitCard extends StatelessWidget {
  final Habit habit;
  final AppController controller;

  const _HabitCard({required this.habit, required this.controller});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final doneKeys = controller.doneKeysFor(habit.id);
    final streak = StreakEngine.currentStreak(habit, doneKeys, now);
    final best = StreakEngine.bestStreak(habit, doneKeys, now);
    final rate = StreakEngine.completionRate(habit, doneKeys, now);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(habit.emoji, style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 10),
                Expanded(child: Text(habit.name, style: theme.textTheme.titleMedium)),
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'edit') {
                      // ignore: use_build_context_synchronously
                      await HabitsScreen(controller: controller)._editHabit(context, habit: habit);
                    } else if (v == 'delete') {
                      await controller.deleteHabit(habit);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Изменить')),
                    PopupMenuItem(value: 'delete', child: Text('Удалить')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 6; i >= 0; i--)
                  _dayCircle(addDays(now, -i), doneKeys, theme),
                Text(
                  '🔥 $streak',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(color: theme.colorScheme.primary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(value: rate, minHeight: 6),
                ),
                const SizedBox(width: 10),
                Text('${(rate * 100).round()}% · рекорд $best',
                    style: theme.textTheme.labelSmall),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayCircle(DateTime day, Set<String> doneKeys, ThemeData theme) {
    final key = dateKey(day);
    final done = doneKeys.contains(key);
    final scheduled = habit.scheduledOn(day);
    return GestureDetector(
      onTap: () => controller.toggleHabit(habit, key),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done
              ? theme.colorScheme.primary
              : scheduled
                  ? theme.colorScheme.surfaceContainerHighest
                  : Colors.transparent,
          border: Border.all(
            color: done
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          '${day.day}',
          style: TextStyle(
            fontSize: 11,
            color: done
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.outline,
          ),
        ),
      ),
    );
  }
}
