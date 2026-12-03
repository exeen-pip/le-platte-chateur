import 'package:flutter_test/flutter_test.dart';
import 'package:le_platte_chateur/models/recurrence.dart';
import 'package:le_platte_chateur/models/task.dart';
import 'package:le_platte_chateur/services/key_value_store.dart';
import 'package:le_platte_chateur/services/repository.dart';
import 'package:le_platte_chateur/state/app_controller.dart';

void main() {
  late MemoryStore store;
  late Repository repo;
  late AppController controller;

  setUp(() {
    store = MemoryStore();
    repo = Repository(store);
    controller = AppController(repo);
  });

  test('add and persist task', () async {
    await controller.addTask(title: 'Раз');
    expect(controller.data.tasks.length, 1);
    final raw = store.getString(Repository.dataKey);
    expect(raw, isNotNull);

    final repo2 = Repository(store);
    await repo2.load();
    expect(repo2.data.tasks.length, 1);
    expect(repo2.data.tasks.values.first.title, 'Раз');
  });

  test('quickAdd parses date and creates recurring task', () async {
    final task = await controller.quickAdd('тренировка завтра в 9:00');
    expect(task, isNotNull);
    expect(controller.todayTasks, isEmpty);
    expect(controller.inboxTasks, isEmpty);
    expect(task!.dueDate, isNotNull);
  });

  test('delete leaves tombstone', () async {
    final task = await controller.addTask(title: 'Временно');
    await controller.deleteTask(task);
    expect(controller.inboxTasks, isEmpty);
    expect(task.isDeleted, isFalse); // исходный объект не изменился
    expect(controller.data.tasks[task.id]!.isDeleted, isTrue);
  });

  test('undo delete restores task', () async {
    final task = await controller.addTask(title: 'Верни меня');
    await controller.deleteTask(task);
    expect(controller.inboxTasks, isEmpty);
    await controller.undo();
    expect(controller.inboxTasks.length, 1);
    expect(controller.inboxTasks.first.title, 'Верни меня');
  });

  test('undo new task removes it', () async {
    await controller.addTask(title: 'Лишняя');
    await controller.undo();
    expect(controller.inboxTasks, isEmpty);
  });

  test('recurring task spawns next instance on done', () async {
    final task = await controller.addTask(
      title: 'Зарядка',
      dueDate: '2026-02-10',
    );
    await controller.updateTask(
      task.copyWith(
        recurrence: const Recurrence(freq: RecurrenceFreq.daily),
      ),
    );
    final active = controller.tasksDueOn('2026-02-10').first;
    await controller.toggleDone(active);
    expect(controller.todayTasks.where((t) => t.isDone).length, 1);
    // следующий экземпляр создан на 11-е
    expect(controller.tasksDueOn('2026-02-11').length, 1);
  });

  test('quickAdd with unknown project creates it', () async {
    await controller.quickAdd('купить грунт @ремонт');
    expect(controller.projects.map((p) => p.name), contains('ремонт'));
  });
}
