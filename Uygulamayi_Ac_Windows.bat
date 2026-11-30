@echo off
rem Uygulamayi Windows masaustu surumu olarak acar.
rem Gereken: Visual Studio Installer > C++ ATL for latest build tools.
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\calistir.ps1" windows
