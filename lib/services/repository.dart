import 'dart:convert';

import '../models/goal.dart';
import '../models/habit.dart';
import '../models/project.dart';
import '../models/task.dart';
import 'key_value_store.dart';

/// Полное состояние данных приложения.
class AppData {
  final Map<String, Task> tasks;
  final Map<String, Project> projects;
  final Map<String, Habit> habits;
  final Map<String, HabitEntry> habitEntries;
  final Map<String, Goal> goals;
  final Map<String, Note> notes;

  /// Сколько раз каждый тег был использован при создании задач.
  final Map<String, int> tagUsage;

  /// Теги, скрытые пользователем из подсказок быстрого ввода.
  final Set<String> hiddenTags;

  AppData({
    Map<String, Task>? tasks,
    Map<String, Project>? projects,
    Map<String, Habit>? habits,
    Map<String, HabitEntry>? habitEntries,
    Map<String, Goal>? goals,
    Map<String, Note>? notes,
    Map<String, int>? tagUsage,
    Set<String>? hiddenTags,
  })  : tasks = tasks ?? {},
        projects = projects ?? {},
        habits = habits ?? {},
        habitEntries = habitEntries ?? {},
        goals = goals ?? {},
        notes = notes ?? {},
        tagUsage = tagUsage ?? {},
        hiddenTags = hiddenTags ?? {};

  Map<String, Object?> toJson() => {
        'version': 1,
        'tasks': tasks.values.map((t) => t.toJson()).toList(),
        'projects': projects.values.map((p) => p.toJson()).toList(),
        'habits': habits.values.map((h) => h.toJson()).toList(),
        'habitEntries': habitEntries.values.map((e) => e.toJson()).toList(),
        'goals': goals.values.map((g) => g.toJson()).toList(),
        'notes': notes.values.map((n) => n.toJson()).toList(),
        'tagUsage': tagUsage,
        'hiddenTags': hiddenTags.toList()..sort(),
      };

  static AppData fromJson(Map<String, Object?> json) {
    List<Map<String, Object?>> listOf(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return [
        for (final item in raw)
          if (item is Map) item.cast<String, Object?>(),
      ];
    }

    Map<String, T> byId<T extends Object>(List<T> items, String Function(T) id) =>
        {for (final item in items) id(item): item};

    final usageRaw = json['tagUsage'];
    return AppData(
      tagUsage: usageRaw is Map ? usageRaw.cast<String, int>() : null,
      hiddenTags: json['hiddenTags'] is List
          ? {
              for (final t in json['hiddenTags'] as List)
                if (t is String && t.isNotEmpty) t,
            }
          : null,
      tasks: byId(
          [
            for (final t in listOf('tasks'))
              if (t['id'] is String) Task.fromJson(t)
          ],
          (t) => t.id),
      projects: byId(
          [
            for (final p in listOf('projects'))
              if (p['id'] is String) Project.fromJson(p)
          ],
          (p) => p.id),
      habits: byId(
          [
            for (final h in listOf('habits'))
              if (h['id'] is String) Habit.fromJson(h)
          ],
          (h) => h.id),
      habitEntries: byId(
          [
            for (final e in listOf('habitEntries'))
              if (e['habitId'] is String && e['date'] is String)
                HabitEntry.fromJson(e)
          ],
          (e) => e.key),
      goals: byId(
          [
            for (final g in listOf('goals'))
              if (g['id'] is String) Goal.fromJson(g)
          ],
          (g) => g.id),
      notes: byId(
          [
            for (final n in listOf('notes'))
              if (n['id'] is String) Note.fromJson(n)
          ],
          (n) => n.id),
    );
  }
}

/// Репозиторий: держит данные в памяти, сохраняет снимок JSON в KeyValueStore.
///
/// Все мутации проходят через [mutate] — он обновляет данные и сохраняет
/// снимок на диск. Tombstones (deletedAt) сохраняются для синхронизации
/// удалений между устройствами.
class Repository {
  static const dataKey = 'lpc_data_v1';
  static const settingsKey = 'lpc_settings_v1';

  final KeyValueStore store;
  AppData data;

  Repository(this.store, {AppData? initial}) : data = initial ?? AppData();

  Future<void> load() async {
    final raw = store.getString(dataKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final json = jsonDecode(raw);
      if (json is Map) {
        data = AppData.fromJson(json.cast<String, Object?>());
      }
    } on FormatException {
      // повреждённый снимок игнорируем — начинаем с пустых данных
    }
  }

  Future<void> save() async {
    await store.setString(dataKey, jsonEncode(data.toJson()));
  }

  /// Атомарная мутация данных с последующим сохранением.
  Future<void> mutate(void Function(AppData data) fn) async {
    fn(data);
    await save();
  }

  /// Заменяет все данные целиком (импорт бэкапа, слияние при синке).
  Future<void> replaceAll(AppData newData) async {
    data = newData;
    await save();
  }

  // ---------- настройки (тема, синк) ----------

  Map<String, Object?> get settings {
    final raw = store.getString(settingsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final json = jsonDecode(raw);
      if (json is Map) return json.cast<String, Object?>();
    } on FormatException {
      // ignore
    }
    return {};
  }

  Future<void> setSetting(String key, Object? value) async {
    final s = settings;
    if (value == null) {
      s.remove(key);
    } else {
      s[key] = value;
    }
    await store.setString(settingsKey, jsonEncode(s));
  }
}
