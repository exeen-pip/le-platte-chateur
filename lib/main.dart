import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'services/shared_prefs_store.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(LePlatteApp(store: SharedPreferencesStore(prefs)));
}
