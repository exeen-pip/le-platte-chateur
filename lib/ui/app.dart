import 'dart:async';

import 'package:flutter/material.dart';

import '../services/key_value_store.dart';
import '../services/repository.dart';
import '../state/app_controller.dart';
import 'screens/calendar_screen.dart';
import 'screens/goals_screen.dart';
import 'screens/habits_screen.dart';
import 'screens/inbox_screen.dart';
import 'screens/notes_screen.dart';
import 'screens/projects_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/today_screen.dart';
import 'theme.dart';

/// Корневой виджет: создаёт контроллер, применяет тему, слушает данные.
class LePlatteApp extends StatefulWidget {
  final KeyValueStore store;

  const LePlatteApp({super.key, required this.store});

  @override
  State<LePlatteApp> createState() => _LePlatteAppState();
}

class _LePlatteAppState extends State<LePlatteApp> {
  late final AppController controller;
  bool ready = false;

  @override
  void initState() {
    super.initState();
    controller = AppController(Repository(widget.store));
    _init();
  }

  Future<void> _init() async {
    await controller.repo.load();
    if (!mounted) return;
    setState(() => ready = true);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return const MaterialApp(
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    return AppInheritedController(
      controller: controller,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final settings = controller.repo.settings;
          final modeRaw = settings['themeMode'];
          final mode = modeRaw == 'light'
              ? ThemeMode.light
              : modeRaw == 'dark'
                  ? ThemeMode.dark
                  : ThemeMode.system;
          final accentKey = settings['accentColor'];
          final accent = AppTheme.accentChoices[accentKey] ??
              AppTheme.accentChoices['индиго']!;
          final scaleRaw = settings['textScale'];
          final textScale =
              (scaleRaw is num ? scaleRaw.toDouble() : 1.0).clamp(0.7, 1.6);
          return MaterialApp(
            title: 'Le Platte-Chateur',
            theme: AppTheme.light(accent),
            darkTheme: AppTheme.dark(accent),
            themeMode: mode,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: AppHome(controller: controller),
          );
        },
      ),
    );
  }
}

/// InheritedWidget с доступом к контроллеру из любого места UI.
class AppInheritedController extends InheritedNotifier<AppController> {
  const AppInheritedController({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) {
    final widget =
        context.dependOnInheritedWidgetOfExactType<AppInheritedController>();
    assert(widget != null, 'AppInheritedController не найден');
    return widget!.notifier!;
  }
}

/// Оболочка: NavigationBar на узких экранах, NavigationRail на широких.
class AppHome extends StatefulWidget {
  final AppController controller;

  const AppHome({super.key, required this.controller});

  @override
  State<AppHome> createState() => _AppHomeState();
}

class _AppHomeState extends State<AppHome> {
  int _tab = 0;
  StreamSubscription<String>? _snackbarSub;

  @override
  void initState() {
    super.initState();
    _snackbarSub = widget.controller.snackbars.listen((message) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger != null) {
        messenger.showSnackBar(SnackBar(content: Text(message)));
      }
    });
  }

  @override
  void dispose() {
    _snackbarSub?.cancel();
    super.dispose();
  }

  static const _destinations = [
    (icon: Icons.today_outlined, selectedIcon: Icons.today, label: 'Сегодня'),
    (icon: Icons.inbox_outlined, selectedIcon: Icons.inbox, label: 'Входящие'),
    (icon: Icons.calendar_month_outlined,
        selectedIcon: Icons.calendar_month,
        label: 'Календарь'),
    (icon: Icons.track_changes_outlined,
        selectedIcon: Icons.track_changes,
        label: 'Привычки'),
    (icon: Icons.emoji_events_outlined,
        selectedIcon: Icons.emoji_events,
        label: 'Цели'),
    (icon: Icons.sticky_note_2_outlined,
        selectedIcon: Icons.sticky_note_2,
        label: 'Заметки'),
    (icon: Icons.folder_outlined, selectedIcon: Icons.folder, label: 'Проекты'),
    (icon: Icons.settings_outlined,
        selectedIcon: Icons.settings,
        label: 'Настройки'),
  ];

  void _openTab(int index) {
    if (index >= 0 && index < _destinations.length) {
      setState(() => _tab = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(builder: (context, constraints) {
          final wide = constraints.maxWidth >= 720;
          if (wide) {
            return Row(
              children: [
                NavigationRail(
                  selectedIndex: _tab,
                  onDestinationSelected: (i) => setState(() => _tab = i),
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final d in _destinations)
                      NavigationRailDestination(
                        icon: Icon(d.icon),
                        selectedIcon: Icon(d.selectedIcon),
                        label: Text(d.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: _screen(controller)),
              ],
            );
          }
          return Column(
            children: [
              Expanded(child: _screen(controller)),
              NavigationBar(
                selectedIndex: _tab.clamp(0, 4),
                onDestinationSelected: _openTab,
                destinations: [
                  for (final d in _destinations.sublist(0, 5))
                    NavigationDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon),
                      label: d.label,
                    ),
                ],
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _screen(AppController controller) {
    switch (_tab) {
      case 0:
        return TodayScreen(controller: controller, onOpenTab: _openTab);
      case 1:
        return InboxScreen(controller: controller, onOpenTab: _openTab);
      case 2:
        return CalendarScreen(controller: controller);
      case 3:
        return HabitsScreen(controller: controller);
      case 4:
        return GoalsScreen(controller: controller);
      case 5:
        return NotesScreen(controller: controller);
      case 6:
        return ProjectsScreen(controller: controller);
      case 7:
        return SettingsScreen(controller: controller);
      default:
        return TodayScreen(controller: controller, onOpenTab: _openTab);
    }
  }
}
