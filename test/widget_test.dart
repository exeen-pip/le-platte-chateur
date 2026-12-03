import 'package:flutter_test/flutter_test.dart';
import 'package:le_platte_chateur/services/key_value_store.dart';
import 'package:le_platte_chateur/ui/app.dart';

void main() {
  testWidgets('smoke: app boots into today screen', (tester) async {
    await tester.pumpWidget(LePlatteApp(store: MemoryStore()));
    await tester.pumpAndSettle();
    expect(find.text('Сегодня'), findsWidgets);
  });
}
