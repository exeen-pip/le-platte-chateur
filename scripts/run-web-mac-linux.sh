#!/bin/sh
# Le Platte-Chateur: запуск веб-версии локально.
# Flutter-web не работает через file:// — нужен локальный сервер.
cd "$(dirname "$0")"
if command -v python3 >/dev/null 2>&1; then
  (sleep 1; xdg-open http://localhost:8080/ 2>/dev/null || open http://localhost:8080/ 2>/dev/null) &
  python3 -m http.server 8080
elif command -v python >/dev/null 2>&1; then
  python -m http.server 8080
else
  echo "Python не найден. Установи python3 или открой папку через VS Code Live Server."
fi
