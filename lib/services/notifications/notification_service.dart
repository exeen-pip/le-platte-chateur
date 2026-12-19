import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Обёртка над локальными уведомлениями Android.
///
/// На вебе и в тестах сервис остаётся выключенным (`enabled == false`) —
/// все вызовы становятся no-op. Часовой пояс не требует IANA-имени:
/// момент переводится в UTC-инстант через локальное смещение целевого дня,
/// так что переходы на летнее/зимнее время учитываются.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  /// true после успешной инициализации (только реальные Android-запуски).
  bool enabled = false;

  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;
    try {
      tzdata.initializeTimeZones();
      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(initSettings);
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      // Android 12+: без этого разрешения система может молча отклонять
      // будильники. Просим аккуратно — откроется системный диалог.
      await android?.requestExactAlarmsPermission();
      await android?.createNotificationChannel(const AndroidNotificationChannel(
        'lpc_reminders',
        'Напоминания',
        description: 'Напоминания о задачах и планах на день',
        importance: Importance.high,
      ));
      enabled = true;
    } catch (_) {
      enabled = false;
    }
  }

  /// Одноразовое уведомление в момент [when] (локальное время).
  Future<void> scheduleAt(int id, String title, String body, DateTime when) async {
    if (!enabled || kIsWeb) return;
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        _tzInstant(when),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'lpc_reminders',
            'Напоминания',
            channelDescription: 'Напоминания о задачах и планах на день',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {
      // уведомления не критичны: любая ошибка плагина не должна ронять приложение
    }
  }

  /// Ежедневное уведомление в один и тот же локальный момент.
  Future<void> scheduleDailyAt(
      int id, String title, String body, DateTime firstWhen) async {
    if (!enabled || kIsWeb) return;
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        _tzInstant(firstWhen),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'lpc_reminders',
            'Напоминания',
            channelDescription: 'Напоминания о задачах и планах на день',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {
      // ignore
    }
  }

  /// Показать уведомление прямо сейчас (кнопка «Проверить» в настройках).
  Future<void> showNow(int id, String title, String body) async {
    if (!enabled || kIsWeb) return;
    try {
      await _plugin.show(
        id,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'lpc_reminders',
            'Напоминания',
            channelDescription: 'Напоминания о задачах и планах на день',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {
      // ignore
    }
  }

  Future<void> cancel(int id) async {
    if (!enabled || kIsWeb) return;
    try {
      await _plugin.cancel(id);
    } catch (_) {
      // ignore
    }
  }

  Future<void> cancelAll() async {
    if (!enabled || kIsWeb) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {
      // ignore
    }
  }

  /// Локальное время -> абсолютный UTC-инстант (TZDateTime в зоне UTC).
  tz.TZDateTime _tzInstant(DateTime localWhen) {
    final instant = localWhen.subtract(localWhen.timeZoneOffset);
    return tz.TZDateTime.utc(instant.year, instant.month, instant.day,
        instant.hour, instant.minute, instant.second);
  }
}
