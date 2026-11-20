@echo off
chcp 65001 >nul
rem ============================================================
rem  Foil Studio - pick a holographic style and apply it to cards.
rem  This scene is NOT part of the normal game; it is a tool.
rem  Double-click this file to open it.
rem ============================================================
"C:\Users\Administrator\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --path "%~dp0." foil_studio.tscn
if errorlevel 1 pause
