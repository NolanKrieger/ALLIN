@echo off
echo Starting Flutter on multiple platforms...

start "Flutter Windows" cmd /k "cd /d %~dp0 && flutter run -d windows"
start "Flutter Chrome" cmd /k "cd /d %~dp0 && flutter run -d chrome"
start "Flutter Edge" cmd /k "cd /d %~dp0 && flutter run -d edge"

echo All platforms launched in separate terminals.
