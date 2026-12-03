import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:le_platte_chateur/models/task.dart';
import 'package:le_platte_chateur/services/key_value_store.dart';
import 'package:le_platte_chateur/services/repository.dart';
import 'package:le_platte_chateur/services/sync/sync_engine.dart';

Task task(String id, String title, DateTime updated, {bool deleted = false}) {
  final base = Task(
    id: id,
    title: title,
    createdAt: DateTime(2026, 1, 1),
    updatedAt: updated,
  );
  return deleted
      ? base.copyWith(deletedAt: updated, updatedAt: updated)
      : base;
}

void main() {
  test('merge: newer edit wins', () {
    final a = AppData(tasks: {'1': task('1', 'старая', DateTime(2026, 1, 1))});
    final b = AppData(tasks: {'1': task('1', 'новая', DateTime(2026, 1, 2))});
    final m = SyncMerger.merge(a, b);
    expect(m.tasks['1']!.title, 'новая');
  });

  test('merge: both sides new tasks union', () {
    final a = AppData(tasks: {'1': task('1', 'A', DateTime(2026, 1, 1))});
    final b = AppData(tasks: {'2': task('2', 'B', DateTime(2026, 1, 1))});
    final m = SyncMerger.merge(a, b);
    expect(m.tasks.keys.toSet(), {'1', '2'});
  });

  test('merge: fresh tombstone beats older edit', () {
    final a = AppData(tasks: {'1': task('1', 'правка', DateTime(2026, 1, 3))});
    final b = AppData(
        tasks: {'1': task('1', 'x', DateTime(2026, 1, 4), deleted: true)});
    final m = SyncMerger.merge(a, b);
    expect(m.tasks['1']!.isDeleted, isTrue);
  });

  test('merge: older tombstone loses to newer edit', () {
    final a = AppData(
        tasks: {'1': task('1', 'x', DateTime(2026, 1, 2), deleted: true)});
    final b = AppData(tasks: {'1': task('1', 'воскресла', DateTime(2026, 1, 5))});
    final m = SyncMerger.merge(a, b);
    expect(m.tasks['1']!.isDeleted, isFalse);
    expect(m.tasks['1']!.title, 'воскресла');
  });

  test('sync engine: empty cloud gets local upload', () async {
    final store = MemoryStore();
    final repo = Repository(store);
    final remote = MemoryStore();
    final adapter = FakeAdapter(remote);
    final engine = SyncEngine(repo, adapter);

    final t = Task(
      id: '1',
      title: 'Локальная',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    await repo.mutate((d) => d.tasks['1'] = t);

    final result = await engine.synchronize();
    expect(result.ok, isTrue);
    expect(remote.getString('data'), contains('Локальная'));
  });

  test('sync engine: remote task arrives locally', () async {
    final store = MemoryStore();
    final repo = Repository(store);
    final remote = MemoryStore();
    final remoteRepo = Repository(remote);
    final rt = Task(
      id: '2',
      title: 'С ноутбука',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    await remoteRepo.mutate((d) => d.tasks['2'] = rt);
    // ручная выкладка файла синка в «облако»
    await remote.setString('data', jsonEncode(remoteRepo.data.toJson()));

    final result = await SyncEngine(repo, FakeAdapter(remote)).synchronize();
    expect(result.ok, isTrue);
    expect(repo.data.tasks['2']!.title, 'С ноутбука');
  });
}

class FakeAdapter implements SyncAdapter {
  final MemoryStore store;
  FakeAdapter(this.store);

  @override
  String get name => 'fake';
  @override
  String get description => 'fake';

  @override
  Future<String?> download() async => store.getString('data');

  @override
  Future<void> upload(String content) => store.setString('data', content);
}
