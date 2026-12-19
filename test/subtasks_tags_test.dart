import 'package:flutter_test/flutter_test.dart';
import 'package:le_platte_chateur/models/date_utils.dart';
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

  group('подзадачи', () {
    test('создание, чтение, прогресс', () async {
      final parent = await controller.addTask(title: 'Сделать химию');
      expect(controller.subtasksOf(parent.id), isEmpty);

      final s1 = await controller.addSubtask(parent, 'Написать конспект');
      final s2 = await controller.addSubtask(parent, 'Решить задачи');
      expect(controller.subtasksOf(parent.id).length, 2);
      expect(s1.parentId, parent.id);
      expect(s2.projectId, parent.projectId);

      var (done, total) = controller.subtaskProgress(parent.id);
      expect((done, total), (0, 2));

      await controller.toggleDone(s1);
      (done, total) = controller.subtaskProgress(parent.id);
      expect((done, total), (1, 2));
    });

    test('подзадачи не попадают в списки верхнего уровня', () async {
      final today = dateKey(DateTime.now());
      final parent = await controller.addTask(title: 'Родитель', dueDate: today);
      final sub = await controller.addSubtask(parent, 'Внутренняя');
      await controller.updateTask(sub.copyWith(dueDate: today));

      expect(controller.todayTasks.length, 1);
      expect(controller.todayTasks.first.id, parent.id);
      expect(controller.tasksDueOn(today).length, 1);
      expect(controller.doneTasks(), isEmpty);

      await controller.toggleDone(sub);
      // волна 3: единственная мини-задача готова — родитель закрылся сам,
      // а сама подзадача в списки верхнего уровня не попадает
      expect(controller.doneTasks().map((t) => t.id), [parent.id]);
      expect(controller.subtaskProgress(parent.id), (1, 1));
    });

    test('удаление родителя удаляет подзадачи', () async {
      final parent = await controller.addTask(title: 'Родитель');
      final s1 = await controller.addSubtask(parent, 'Раз');
      final s2 = await controller.addSubtask(parent, 'Два');

      await controller.deleteTask(parent);

      expect(controller.data.tasks[parent.id]!.isDeleted, isTrue);
      expect(controller.subtasksOf(parent.id), isEmpty);
      expect(controller.data.tasks[s1.id]!.isDeleted, isTrue);
      expect(controller.data.tasks[s2.id]!.isDeleted, isTrue);
    });

    test('undo возвращает родителя и подзадачи одним нажатием', () async {
      final parent = await controller.addTask(title: 'Родитель');
      final s1 = await controller.addSubtask(parent, 'Раз');
      final s2 = await controller.addSubtask(parent, 'Два');
      await controller.deleteTask(parent);

      await controller.undo();
      expect(controller.data.tasks[parent.id]!.isDeleted, isFalse);
      expect(controller.data.tasks[s1.id]!.isDeleted, isFalse);
      expect(controller.data.tasks[s2.id]!.isDeleted, isFalse);
      expect(controller.subtasksOf(parent.id).length, 2);
    });
  });

  group('память тегов', () {
    test('подсказка появляется после 3 использований', () async {
      await controller.addTask(title: 'А', tags: {'спорт'});
      await controller.addTask(title: 'Б', tags: {'спорт'});
      expect(controller.tagSuggestions, isEmpty);

      await controller.addTask(title: 'В', tags: {'спорт'});
      expect(controller.tagSuggestions, ['спорт']);
    });

    test('подсказки сортируются по частоте', () async {
      for (var i = 0; i < 3; i++) {
        await controller.addTask(title: 'а$i', tags: {'редкий'});
      }
      for (var i = 0; i < 4; i++) {
        await controller.addTask(title: 'б$i', tags: {'частый'});
      }
      expect(controller.tagSuggestions, ['частый', 'редкий']);
    });

    test('скрытый тег не подсказывается и переживает перезагрузку', () async {
      for (var i = 0; i < 3; i++) {
        await controller.addTask(title: 'а$i', tags: {'работа'});
      }
      await controller.hideTagSuggestion('работа');
      expect(controller.tagSuggestions, isEmpty);

      final raw = store.getString(Repository.dataKey);
      expect(raw, contains('hiddenTags'));

      final repo2 = Repository(store);
      await repo2.load();
      final controller2 = AppController(repo2);
      expect(controller2.tagSuggestions, isEmpty);
    });

    test('быстрый ввод считает использованные теги', () async {
      await controller.quickAdd('раз #работа');
      await controller.quickAdd('два #работа');
      await controller.quickAdd('три #работа');
      expect(controller.tagSuggestions, ['работа']);
      expect(controller.data.tagUsage['работа'], 3);
    });
  });

  group('перенос на завтра', () {
    test('задача со сроком уезжает на завтра', () async {
      final today = dateKey(DateTime.now());
      final task = await controller.addTask(title: 'Дело', dueDate: today);
      await controller.moveToTomorrow(task);

      final tomorrow = dateKey(DateTime.now().add(const Duration(days: 1)));
      expect(controller.tasksDueOn(tomorrow).length, 1);
      expect(controller.tasksDueOn(today), isEmpty);
    });

    test('задача без срока получает завтра', () async {
      final task = await controller.addTask(title: 'Без даты');
      await controller.moveToTomorrow(task);

      final tomorrow = dateKey(DateTime.now().add(const Duration(days: 1)));
      expect(controller.tasksDueOn(tomorrow).length, 1);
    });
  });
}
