@echo off
chcp 65001 >nul
rem 单张原型卡：只看材质本身（含 4 度倾斜），不带游戏界面
"C:\Users\Administrator\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --path "%~dp0." holo_proto.tscn
