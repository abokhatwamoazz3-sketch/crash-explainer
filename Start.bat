@echo off
rem Starts crash-explainer. Windows asks for administrator rights.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0crashex.ps1"
