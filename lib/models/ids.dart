import 'dart:math';

/// Генератор уникальных идентификаторов без внешних зависимостей.
///
/// Формат: время (base36) + случайная часть (base36), 22–24 символа,
/// достаточно уникален для клиентской синхронизации без сервера.
String newId([Random? rng]) {
  final r = rng ?? Random.secure();
  final now = DateTime.now().microsecondsSinceEpoch;
  final timePart = now.toRadixString(36);
  const len = 10;
  const chars = '0123456789abcdefghijklmnopqrstuvwxyz';
  final sb = StringBuffer();
  for (var i = 0; i < len; i++) {
    sb.write(chars[r.nextInt(chars.length)]);
  }
  return '$timePart-$sb';
}
