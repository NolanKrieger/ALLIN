@echo off
echo Starting poker server and Flutter on multiple platforms with test accounts...

REM Start the poker server first (required for Windows auth + game socket)
start "Poker Server" cmd /k "cd /d %~dp0\poker-server && npm run dev"

REM Wait for server to start before launching clients
echo Waiting for poker server to start...
timeout /t 4 /nobreak >nul

start "Flutter Windows" cmd /k "cd /d %~dp0 && flutter run -d windows --dart-define=AUTO_LOGIN_USER=TestPlayer1 --dart-define=AUTO_LOGIN_PASS=test123456"

REM Single web build served to both browsers (avoids build conflicts).
REM Auto-login credentials passed via URL query params.
start "Flutter Web Server" cmd /k "cd /d %~dp0 && flutter run -d web-server --web-port=5555"

REM Wait for web compilation to finish
echo Waiting for web build to compile...
timeout /t 30 /nobreak >nul

REM Open browsers — credentials are read from query params in main()
start "" chrome "http://localhost:5555/?autoUser=TestPlayer2&autoPass=test123456"
timeout /t 3 /nobreak >nul
start "" msedge "http://localhost:5555/?autoUser=TestPlayer3&autoPass=test123456"

echo All platforms launched.
