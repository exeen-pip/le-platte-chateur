import 'package:flutter/material.dart';

import '../../models/ids.dart';
import '../../models/project.dart';
import '../../state/app_controller.dart';
import '../widgets/task_tile.dart';
import '../widgets/task_edit_sheet.dart';

/// Экран проектов: список + создание/редактирование.
class ProjectsScreen extends StatelessWidget {
  final AppController controller;

  const ProjectsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final projects = controller.projects;
    final archived = controller.archivedProjects;
    return Scaffold(
      appBar: AppBar(title: const Text('Проекты')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editProject(context),
        child: const Icon(Icons.add),
      ),
      body: projects.isEmpty && archived.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.folder_outlined, size: 48),
                    SizedBox(height: 12),
                    Text('Пока нет проектов'),
                    SizedBox(height: 6),
                    Text(
                      'Проекты группируют задачи: «Ремонт», «Работа», «Учёба».',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                for (final p in projects)
                  ListTile(
                    leading: Text(p.emoji, style: const TextStyle(fontSize: 24)),
                    title: Text(p.name),
                    subtitle: Text(
                        '${controller.tasksByProject(p.id).length} активных задач'),
                    onTap: () => _openProject(context, p),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'edit') {
                          // ignore: use_build_context_synchronously
                          await _editProject(context, project: p);
                        } else if (v == 'archive') {
                          await controller.saveProject(p.copyWith(archived: true));
                        } else if (v == 'delete') {
                          await controller.deleteProject(p);
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'edit', child: Text('Изменить')),
                        PopupMenuItem(value: 'archive', child: Text('В архив')),
                        PopupMenuItem(value: 'delete', child: Text('Удалить')),
                      ],
                    ),
                  ),
                if (archived.isNotEmpty)
                  ExpansionTile(
                    title: Text('Архив (${archived.length})'),
                    children: [
                      for (final p in archived)
                        ListTile(
                          leading: Text(p.emoji),
                          title: Text(p.name),
                          trailing: TextButton(
                            onPressed: () =>
                                controller.saveProject(p.copyWith(archived: false)),
                            child: const Text('Вернуть'),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }

  void _openProject(BuildContext context, Project project) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ProjectDetailScreen(
          controller: controller,
          project: project,
        ),
      ),
    );
  }

  Future<void> _editProject(BuildContext context, {Project? project}) async {
    final nameCtrl = TextEditingController(text: project?.name ?? '');
    var emoji = project?.emoji ?? '📁';
    var color = project?.colorValue ?? 0x4F6BED;
    const emojis = ['📁', '💼', '🏠', '🎓', '🎨', '🏃', '💡'];
    const colors = [0x4F6BED, 0x2FA96E, 0xF08C3A, 0xE8618C, 0x2BB3A3, 0x8B5CF6];
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(project == null ? 'Новый проект' : 'Проект'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: project == null,
                decoration: const InputDecoration(labelText: 'Название'),
              ),
              const SizedBox(height: 8),
              Wrap(
                children: [
                  for (final e in emojis)
                    IconButton(
                      onPressed: () => setState(() => emoji = e),
                      icon: Text(e, style: const TextStyle(fontSize: 20)),
                      color: emoji == e ? Theme.of(context).colorScheme.primary : null,
                    ),
                ],
              ),
              Wrap(
                children: [
                  for (final c in colors)
                    IconButton(
                      onPressed: () => setState(() => color = c),
                      icon: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(c),
                          border: color == c
                              ? Border.all(width: 3, color: Colors.black54)
                              : null,
                        ),
                      ),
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
      if (project == null) {
        await controller.saveProject(
          Project(
            id: newId(),
            name: name,
            emoji: emoji,
            colorValue: color,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
          isNew: true,
        );
      } else {
        await controller.saveProject(
          project.copyWith(name: name, emoji: emoji, colorValue: color),
        );
      }
    }
  }
}

/// Детали проекта: список задач проекта.
class ProjectDetailScreen extends StatelessWidget {
  final AppController controller;
  final Project project;

  const ProjectDetailScreen({
    super.key,
    required this.controller,
    required this.project,
  });

  @override
  Widget build(BuildContext context) {
    final tasks = controller.tasksByProject(project.id);
    return Scaffold(
      appBar: AppBar(
        title: Text('${project.emoji} ${project.name}'),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () =>
            showTaskEditSheet(context, controller: controller, projectId: project.id),
        child: const Icon(Icons.add),
      ),
      body: tasks.isEmpty
          ? const Center(child: Text('В проекте пока нет задач'))
          : ListView.builder(
              itemCount: tasks.length,
              itemBuilder: (context, i) =>
                  TaskTile(task: tasks[i], controller: controller),
            ),
    );
  }
}
