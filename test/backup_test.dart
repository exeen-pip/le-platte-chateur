import 'package:flutter_test/flutter_test.dart';
import 'package:le_platte_chateur/models/task.dart';
import 'package:le_platte_chateur/services/backup_service.dart';
import 'package:le_platte_chateur/services/key_value_store.dart';
import 'package:le_platte_chateur/services/repository.dart';

void main() {
  test('export / import roundtrip', () {
    final store = MemoryStore();
    final repo = Repository(store);
    repo.data.tasks['1'] = Task(
      id: '1',
      title: 'Бэкап-тест',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

    final json = BackupService.exportJson(repo);
    expect(json, contains('le-platte-chateur'));

    final restored = BackupService.importJson(json);
    expect(restored.tasks['1']!.title, 'Бэкап-тест');
  });

  test('import rejects foreign file', () {
    expect(
      () => BackupService.importJson('{"app":"other-app"}'),
      throwsFormatException,
    );
    expect(
      () => BackupService.importJson('[]'),
      throwsFormatException,
    );
  });

  test('import rejects newer backup version', () {
    expect(
      () => BackupService.importJson(
          '{"app":"le-platte-chateur","backupVersion":99,"data":{}}'),
      throwsFormatException,
    );
  });
}
