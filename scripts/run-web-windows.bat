@echo off
rem Le Platte-Chateur: запуск веб-версии локально.
rem Flutter-web не работает через file:// — нужен локальный сервер.
cd /d "%~dp0"
where py >nul 2>nul
if %errorlevel%==0 (
  start http://localhost:8080/
  py -m http.server 8080
  goto :eof
)
where python >nul 2>nul
if %errorlevel%==0 (
  start http://localhost:8080/
  python -m http.server 8080
  goto :eof
)
echo Python не найден. Установи его с https://www.python.org/downloads/
echo или открой папку в VS Code и используй расширение Live Server.
pause
