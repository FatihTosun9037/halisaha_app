@echo off
rem Halı Saha Kampüsü'nü açar. Çift tıklayın.
rem Hedef seçmek için: Uygulamayi_Ac.bat windows | android | chrome
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\calistir.ps1" %*
