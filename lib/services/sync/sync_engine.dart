import 'dart:convert';

import '../../models/date_utils.dart';
import '../repository.dart';

/// Результат одной синхронизации.
class SyncResult {
  final bool ok;
  final String message;
  final DateTime? at;

  const SyncResult(this.ok, this.message, [this.at]);
}

/// Абстракция облачного хранилища: чтение и запись одного файла данных.
abstract class SyncAdapter {
  /// Машиночитаемое имя адаптера ('webdav' и т.п.).
  String get name;

  /// Человеческое описание места хранения (URL и т.п.).
  String get description;

  Future<String?> download();
  Future<void> upload(String content);
}

/// Синхронизационный движок: сливает локальные данные с облачными,
/// записывает результат в облако. Конфликты решаются last-write-wins
/// по `updatedAt`, удаления — через tombstones.
class SyncEngine {
  final Repository repo;
  final SyncAdapter adapter;

  SyncEngine(this.repo, this.adapter);

  Future<SyncResult> synchronize({DateTime? now}) async {
    final moment = now ?? DateTime.now();
    try {
      final remoteRaw = await adapter.download();
      final local = repo.data;

      if (remoteRaw == null || remoteRaw.trim().isEmpty) {
        await adapter.upload(jsonEncode(local.toJson()));
        await repo.setSetting('lastSyncAt', momentToJson(moment));
        return SyncResult(true, 'Загружено в облако (первая синхронизация)', moment);
      }

      final AppData remote;
      try {
        final decoded = jsonDecode(remoteRaw);
        if (decoded is! Map) {
          return const SyncResult(false, 'В облаке файл неподдерживаемого формата');
        }
        remote = AppData.fromJson(decoded.cast<String, Object?>());
      } on FormatException {
        return const SyncResult(false, 'В облаке файл неподдерживаемого формата');
      }

      final merged = SyncMerger.merge(local, remote, now: moment);
      await repo.replaceAll(merged);
      await adapter.upload(jsonEncode(merged.toJson()));
      await repo.setSetting('lastSyncAt', momentToJson(moment));
      return SyncResult(true, 'Синхронизировано', moment);
    } on Exception catch (e) {
      return SyncResult(false, 'Ошибка синхронизации: ${_shortError(e)}');
    }
  }

  static String _shortError(Object e) {
    final s = e.toString();
    return s.length > 200 ? '${s.substring(0, 200)}…' : s;
  }
}

/// Слияние двух состояний данных: last-write-wins по `updatedAt`
/// для каждой сущности, tombstones побеждают удалённое.
class SyncMerger {
  static AppData merge(AppData a, AppData b, {DateTime? now}) {
    return AppData(
      tasks: _mergeMaps(
          a.tasks, b.tasks, (t) => t.updatedAt, (t) => t.deletedAt != null),
      projects: _mergeMaps(a.projects, b.projects, (p) => p.updatedAt,
          (p) => p.deletedAt != null),
      habits: _mergeMaps(
          a.habits, b.habits, (h) => h.updatedAt, (h) => h.deletedAt != null),
      habitEntries: _mergeMaps(a.habitEntries, b.habitEntries,
          (e) => e.updatedAt, (e) => e.deletedAt != null),
      goals: _mergeMaps(
          a.goals, b.goals, (g) => g.updatedAt, (g) => g.deletedAt != null),
      notes: _mergeMaps(
          a.notes, b.notes, (n) => n.updatedAt, (n) => n.deletedAt != null),
      tagUsage: _mergeUsage(a.tagUsage, b.tagUsage),
      hiddenTags: {...a.hiddenTags, ...b.hiddenTags},
    );
  }

  static Map<String, int> _mergeUsage(
      Map<String, int> a, Map<String, int> b) {
    final result = <String, int>{...a};
    b.forEach((key, value) {
      final current = result[key] ?? 0;
      result[key] = value > current ? value : current;
    });
    return result;
  }

  static Map<String, T> _mergeMaps<T extends Object>(
    Map<String, T> a,
    Map<String, T> b,
    DateTime Function(T) updatedAt,
    bool Function(T) isDeleted,
  ) {
    final result = <String, T>{...a};
    b.forEach((id, valueB) {
      final valueA = result[id];
      if (valueA == null) {
        result[id] = valueB;
        return;
      }
      final aDeleted = isDeleted(valueA);
      final bDeleted = isDeleted(valueB);
      if (aDeleted && bDeleted) {
        result[id] =
            updatedAt(valueA).isAfter(updatedAt(valueB)) ? valueA : valueB;
      } else if (aDeleted || bDeleted) {
        // tombstone побеждает правку, только если он новее
        final deleted = aDeleted ? valueA : valueB;
        final other = aDeleted ? valueB : valueA;
        result[id] =
            updatedAt(deleted).isAfter(updatedAt(other)) ? deleted : other;
      } else {
        result[id] =
            updatedAt(valueB).isAfter(updatedAt(valueA)) ? valueB : valueA;
      }
    });
    return result;
  }
}
