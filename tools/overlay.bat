@echo off
rem Starts the InfiniteArena debug overlay (no console window stays open).
rem To close it: Task Manager -> "Windows PowerShell" -> End task, or run overlay_stop.bat
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0overlay.ps1"
