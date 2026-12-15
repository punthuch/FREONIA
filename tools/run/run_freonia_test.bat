@echo off
rem Double-click: runs run_freonia_test.ps1 from the same folder.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_freonia_test.ps1" %*
pause
