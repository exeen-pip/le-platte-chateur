import 'package:flutter/material.dart';

import '../../models/date_utils.dart';
import '../../state/app_controller.dart';
import '../widgets/task_tile.dart';
import '../widgets/task_edit_sheet.dart';

/// Календарь: месячная сетка + задачи выбранного дня.
class CalendarScreen extends StatefulWidget {
  final AppController controller;

  const CalendarScreen({super.key, required this.controller});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime visible = startOfDay(DateTime.now());
  DateTime selected = startOfDay(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final theme = Theme.of(context);
    final first = DateTime(visible.year, visible.month, 1);
    final leading = isoWeekday(first) - 1;
    final gridStart = addDays(first, -leading);
    final daysInMonth = DateTime(visible.year, visible.month + 1, 0).day;
    final cells = leading + daysInMonth;
    final rows = (cells / 7).ceil();

    final dayTasks = controller.tasksDueOn(dateKey(selected));

    return Scaffold(
      appBar: AppBar(
        title: Text('${monthNamesNom[visible.month - 1]} ${visible.year}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() {
              visible = DateTime(visible.year, visible.month - 1, 1);
            }),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () => setState(() {
              visible = DateTime(visible.year, visible.month + 1, 1);
            }),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showTaskEditSheet(
          context,
          controller: controller,
          initialDueDate: dateKey(selected),
        ),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Row(
            children: [
              for (final w in weekdayShort)
                Expanded(
                  child: Center(
                    child: Text(w, style: theme.textTheme.labelSmall),
                  ),
                ),
            ],
          ),
          for (var r = 0; r < rows; r++)
            Row(
              children: [
                for (var c = 0; c < 7; c++)
                  _buildCell(gridStart, r * 7 + c, daysInMonth, theme),
              ],
            ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Задачи на ${humanDate(selected)}'
                '${dayTasks.isEmpty ? ' — нет' : ' (${dayTasks.length})'}',
                style: theme.textTheme.titleSmall,
              ),
            ),
          ),
          Expanded(
            child: dayTasks.isEmpty
                ? const SizedBox.shrink()
                : ListView.builder(
                    itemCount: dayTasks.length,
                    itemBuilder: (context, i) =>
                        TaskTile(task: dayTasks[i], controller: controller),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCell(DateTime gridStart, int index, int daysInMonth, ThemeData theme) {
    final day = addDays(gridStart, index);
    final inMonth = day.month == visible.month;
    final isToday = isSameDay(day, DateTime.now());
    final isSelected = isSameDay(day, selected);
    final count = widget.controller.tasksDueOn(dateKey(day)).length;
    final bg = isSelected
        ? theme.colorScheme.primaryContainer
        : isToday
            ? theme.colorScheme.surfaceContainerHighest
            : null;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => selected = day),
        child: Container(
          height: 46,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                inMonth ? '${day.day}' : '',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: isToday ? FontWeight.bold : null,
                  color: isToday ? theme.colorScheme.primary : null,
                ),
              ),
              if (count > 0)
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.colorScheme.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
