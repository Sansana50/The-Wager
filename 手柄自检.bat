@echo off
chcp 65001 >nul
rem ============================================================
rem  Gamepad self-check: press any button, see what Godot received.
rem  A tool, not part of the game. Double-click to open.
rem  (Must run with a window: headless cannot enumerate gamepads.)
rem ============================================================
"C:\Users\Administrator\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --path "%~dp0." --script res://tools/pad_live_test.gd
if errorlevel 1 pause
