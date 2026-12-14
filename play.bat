@echo off
rem Starts Eye-Shot from source with the Godot in .tools\godot (no export needed).
rem Double-click for the menu, or pass game options, e.g.:
rem   play.bat --solo --level=warehouse --bots=3
cd /d "%~dp0"
set "GODOT=%~dp0.tools\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
    echo Godot 4.7.2 not found at %GODOT%
    echo Put Godot_v4.7.2-stable_win64.exe in .tools\godot and try again.
    pause
    exit /b 1
)
start "" "%GODOT%" --path "%~dp0." -- %*
