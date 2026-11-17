@echo off
chcp 65001 >nul
rem 双击这个就能在战斗里看到镭射卡面（只影响这一次运行，不改默认）
rem foil = 打开镭射；去掉 foil 就是原来的烘贴图
"C:\Users\Administrator\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --path "%~dp0." main.tscn -- foil
