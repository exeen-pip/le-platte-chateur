import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:le_platte_chateur/services/key_value_store.dart';
import 'package:le_platte_chateur/ui/app.dart';

void main() {
  testWidgets('app renders today screen and adds a task', (tester) async {
    final store = MemoryStore();
    await tester.pumpWidget(LePlatteApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('Сегодня'), findsWidgets);

    await tester.enterText(
      find.byType(TextField).first,
      'написать тесты сегодня',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('написать тесты'), findsOneWidget);
  });

  testWidgets('navigation rail switches to habits tab on wide screen',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(LePlatteApp(store: MemoryStore()));
    await tester.pumpAndSettle();

    expect(find.text('Привычки'), findsWidgets);
    await tester.tap(find.text('Привычки').first);
    await tester.pumpAndSettle();
    expect(find.text('Пока нет привычек'), findsOneWidget);
  });
}
