import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../../services/notifications/notification_planner.dart';
import '../../services/notifications/notification_service.dart';
import '../../services/sync/webdav_adapter.dart';
import '../../state/app_controller.dart';
import '../theme.dart';

/// Настройки: тема, акцент, синхронизация WebDAV, бэкап.
class SettingsScreen extends StatefulWidget {
  final AppController controller;

  const SettingsScreen({super.key, required this.controller});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final settings = widget.controller.repo.settings;
  late final _urlCtrl = TextEditingController(text: '${settings['syncUrl'] ?? ''}');
  late final _userCtrl = TextEditingController(text: '${settings['syncUser'] ?? ''}');
  late final _passCtrl = TextEditingController(text: '${settings['syncPassword'] ?? ''}');
  late final _pathCtrl =
      TextEditingController(text: '${settings['syncPath'] ?? '/le-platte-chateur/data.json'}');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = widget.controller.repo.settings;
    final modeRaw = settings['themeMode'] as String?;
    final accentKey = settings['accentColor'];
    final lastSync = settings['lastSyncAt'];

    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 48),
        children: [
          const ListTile(title: Text('Оформление')),
          RadioListTile<String>(
            title: const Text('Как в системе'),
            value: 'system',
            groupValue: modeRaw ?? 'system',
            onChanged: (v) => _set('themeMode', v),
          ),
          RadioListTile<String>(
            title: const Text('Светлая'),
            value: 'light',
            groupValue: modeRaw,
            onChanged: (v) => _set('themeMode', v),
          ),
          RadioListTile<String>(
            title: const Text('Тёмная'),
            value: 'dark',
            groupValue: modeRaw,
            onChanged: (v) => _set('themeMode', v),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: [
                for (final entry in AppTheme.accentChoices.entries)
                  IconButton(
                    onPressed: () => _set('accentColor', entry.key),
                    icon: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: entry.value,
                        border: accentKey == entry.key
                            ? Border.all(width: 3, color: theme.colorScheme.onSurface)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(),
          const ListTile(title: Text('Размер текста')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: [
                for (final option in const [
                  (0.85, 'Меньше'),
                  (1.0, 'Обычный'),
                  (1.15, 'Крупнее'),
                  (1.3, 'Большой'),
                ])
                  ChoiceChip(
                    label: Text(option.$2),
                    selected:
                        ((settings['textScale'] as num?)?.toDouble() ?? 1.0) ==
                            option.$1,
                    onSelected: (_) => _set('textScale', option.$1),
                  ),
              ],
            ),
          ),
          const Divider(),
          const ListTile(title: Text('Уведомления')),
          SwitchListTile(
            title: const Text('Уведомления'),
            subtitle: const Text('Напоминания о задачах и утреннее оповещение'),
            value: widget.controller.notificationsEnabled,
            onChanged: (v) => widget.controller.setNotificationsEnabled(v),
          ),
          ListTile(
            enabled: widget.controller.notificationsEnabled,
            title: const Text('Время утреннего оповещения'),
            subtitle: Text(
                '${(widget.controller.digestMinute ~/ 60).toString().padLeft(2, '0')}:'
                '${(widget.controller.digestMinute % 60).toString().padLeft(2, '0')}'),
            onTap: () async {
              final m = widget.controller.digestMinute;
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
              );
              if (picked != null) {
                await widget.controller
                    .setDigestMinute(picked.hour * 60 + picked.minute);
              }
            },
          ),
          ListTile(
            enabled: widget.controller.notificationsEnabled,
            title: const Text('Проверить уведомление'),
            subtitle: const Text(
                'Пришлёт тестовое уведомление прямо сейчас (только в приложении на Android)'),
            trailing: const Icon(Icons.notifications_active_outlined),
            onTap: kIsWeb
                ? null
                : () => NotificationService.instance.showNow(
                      digestNotificationId + 1,
                      'Проверка связи',
                      'Если ты это видишь — уведомления работают 🐈',
                    ),
          ),
          SwitchListTile(
            title: const Text('Показывать выполненные задачи'),
            value: widget.controller.showCompleted,
            onChanged: (v) => widget.controller.setShowCompleted(v),
          ),
          const ListTile(title: Text('Синхронизация (WebDAV)')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Адрес WebDAV',
                    hintText: 'https://webdav.yandex.ru',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _userCtrl,
                  decoration: const InputDecoration(labelText: 'Логин'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Пароль приложения',
                    helperText: 'Для Яндекс Диска создайте пароль приложения в настройках',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _pathCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Путь к файлу данных',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: const Icon(Icons.sync),
                  label: const Text('Сохранить и синхронизировать'),
                  onPressed: _sync,
                ),
                if (lastSync is String)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Последняя синхронизация: $lastSync',
                        style: theme.textTheme.bodySmall),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'Данные хранятся в вашем облаке одним JSON-файлом. '
                  'Учётные данные не покидают устройство. Конфликты '
                  'решаются слиянием по времени изменения.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          const Divider(),
          const ListTile(title: Text('Резервная копия')),
          ListTile(
            leading: const Icon(Icons.file_download_outlined),
            title: const Text('Экспортировать (в буфер обмена)'),
            onTap: _export,
          ),
          ListTile(
            leading: const Icon(Icons.file_upload_outlined),
            title: const Text('Импортировать (из буфера обмена)'),
            onTap: _import,
          ),
          const Divider(),
          const ListTile(
            title: Text('О приложении'),
            subtitle: Text(
              'Le Platte-Chateur (le planificateur) v0.1\n'
              'Бесплатный планировщик без аккаунтов и подписок.',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _set(String key, Object? value) async {
    await widget.controller.repo.setSetting(key, value);
    if (mounted) setState(() {});
    widget.controller.notifyChanged();
  }

  Future<void> _sync() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      _show('Укажите адрес WebDAV');
      return;
    }
    await widget.controller.repo.setSetting('syncUrl', url);
    await widget.controller.repo.setSetting('syncUser', _userCtrl.text.trim());
    await widget.controller.repo.setSetting('syncPassword', _passCtrl.text);
    await widget.controller.repo.setSetting(
        'syncPath',
        _pathCtrl.text.trim().isEmpty
            ? '/le-platte-chateur/data.json'
            : _pathCtrl.text.trim());
    widget.controller.syncAdapter = WebDavAdapter(
      client: http.Client(),
      baseUrl: url,
      username: _userCtrl.text.trim(),
      password: _passCtrl.text,
      path: _pathCtrl.text.trim().isEmpty
          ? '/le-platte-chateur/data.json'
          : _pathCtrl.text.trim(),
    );
    await widget.controller.synchronize();
  }

  Future<void> _export() async {
    final json = widget.controller.exportBackup();
    await Clipboard.setData(ClipboardData(text: json));
    _show('Копия скопирована в буфер обмена');
  }

  Future<void> _import() async {
    final data = await Clipboard.getData('text/plain');
    final raw = data?.text;
    if (raw == null || raw.trim().isEmpty) {
      _show('Буфер обмена пуст');
      return;
    }
    try {
      await widget.controller.importBackup(raw);
    } on FormatException catch (e) {
      _show(e.message);
    }
  }

  void _show(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
