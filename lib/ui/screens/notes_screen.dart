import 'package:flutter/material.dart';

import '../../models/date_utils.dart';
import '../../models/goal.dart' show Note;
import '../../models/ids.dart';
import '../../state/app_controller.dart';

/// Экран заметок: список с закреплением сверху.
class NotesScreen extends StatelessWidget {
  final AppController controller;

  const NotesScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final notes = controller.notes;
    return Scaffold(
      appBar: AppBar(title: const Text('Заметки')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editNote(context),
        child: const Icon(Icons.add),
      ),
      body: notes.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.sticky_note_2_outlined, size: 48),
                    SizedBox(height: 12),
                    Text('Пока нет заметок'),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: notes.length,
              itemBuilder: (context, i) {
                final note = notes[i];
                return ListTile(
                  leading: note.pinned
                      ? const Icon(Icons.push_pin)
                      : const Icon(Icons.sticky_note_2_outlined),
                  title: Text(note.title),
                  subtitle: note.body.isEmpty
                      ? null
                      : Text(
                          note.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                  onTap: () => _editNote(context, note: note),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'pin') {
                        await controller.saveNote(note.copyWith(pinned: !note.pinned));
                      } else if (v == 'delete') {
                        await controller.deleteNote(note);
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'pin',
                        child: Text(note.pinned ? 'Открепить' : 'Закрепить'),
                      ),
                      const PopupMenuItem(value: 'delete', child: Text('Удалить')),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Future<void> _editNote(BuildContext context, {Note? note}) async {
    final titleCtrl = TextEditingController(text: note?.title ?? '');
    final bodyCtrl = TextEditingController(text: note?.body ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(note == null ? 'Новая заметка' : 'Заметка'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              autofocus: note == null,
              decoration: const InputDecoration(labelText: 'Заголовок'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: bodyCtrl,
              maxLines: 6,
              decoration: const InputDecoration(hintText: 'Текст…'),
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
    );
    final title = titleCtrl.text.trim();
    if (saved == true && title.isNotEmpty) {
      if (note == null) {
        await controller.saveNote(
          Note(
            id: newId(),
            title: title,
            body: bodyCtrl.text.trim(),
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
          isNew: true,
        );
      } else {
        await controller.saveNote(
          note.copyWith(title: title, body: bodyCtrl.text.trim()),
        );
      }
    }
  }
}
