import 'dart:convert';

import '../models/date_utils.dart';
import 'repository.dart';
import 'sync/sync_engine.dart';

/// Экспорт и импорт полной резервной копии (JSON).
class BackupService {
  static const currentVersion = 1;

  /// Полный снимок данных в виде JSON-строки с метаданными.
  static String exportJson(Repository repo, {DateTime? now}) {
    final moment = now ?? DateTime.now();
    final payload = {
      'app': 'le-platte-chateur',
      'backupVersion': currentVersion,
      'exportedAt': momentToJson(moment),
      'data': repo.data.toJson(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Импорт: возвращает данные из бэкапа. Бросает FormatException при
  /// неподдерживаемом формате.
  static AppData importJson(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('бэкап: ожидался JSON-объект');
    }
    final map = decoded.cast<String, Object?>();
    final app = map['app'];
    if (app is! String || app != 'le-platte-chateur') {
      throw const FormatException('бэкап: это файл другого приложения');
    }
    final version = map['backupVersion'];
    if (version is! int || version > currentVersion) {
      throw const FormatException(
          'бэкап: версия $version новее, чем поддерживает приложение');
    }
    final dataRaw = map['data'];
    if (dataRaw is! Map) {
      throw const FormatException('бэкап: нет блока data');
    }
    return AppData.fromJson(dataRaw.cast<String, Object?>());
  }

  /// Слияние данных бэкапа с текущими (по updatedAt, tombstones учитываются).
  static AppData mergeInto(AppData current, AppData incoming) {
    return SyncMerger.merge(current, incoming, now: DateTime.now());
  }
}
