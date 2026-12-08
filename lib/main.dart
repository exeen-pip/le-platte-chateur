import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'services/notifications/notification_service.dart';
import 'services/shared_prefs_store.dart';
import 'state/app_controller.dart';
import 'services/repository.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final store = SharedPreferencesStore(prefs);
  await NotificationService.instance.init();
  final controller = AppController(Repository(store));
  await controller.repo.load();
  await controller.rescheduleAllNotifications();
  controller.dispose();
  runApp(LePlatteApp(store: store));
}
