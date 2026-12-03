@echo off
rem Stops the InfiniteArena debug overlay.
powershell.exe -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name='powershell.exe'\" | Where-Object { $_.CommandLine -like '*overlay.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }"
