@echo off
chcp 65001 >nul
rem 3D 原型卡：一张有厚度的镭射卡，鼠标在窗口里移动就能看到倾斜和反光
rem 这个场景不在游戏里，是独立验证用的；游戏正常启动不包含它
"C:\Users\Administrator\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --path "%~dp0." holo_proto.tscn
