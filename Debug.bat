@echo off
rem Same as Launcher.bat but keeps a console open so errors can be read.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0launcher.ps1"
pause
