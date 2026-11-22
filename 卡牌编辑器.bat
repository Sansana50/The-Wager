@echo off
rem ============================================================
rem  Card Editor for "Xia Zhu" (Roguelike Card M0)
rem  Edit card names and the three levels of card-face text.
rem  Changes are saved to user://card_overrides.cfg
rem  (display text only - no stats are touched).
rem ============================================================
chcp 65001 >nul
"C:\Users\Administrator\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --path "%~dp0." card_editor.tscn
if errorlevel 1 pause
