@echo off
rem Opens the Sifu Custom Level settings window by hand (F6 in game does the same). Changes apply to the next Custom Level run.
start "" powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0customlevel.ps1"
