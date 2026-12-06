@echo off
chcp 65001 >nul
rem ============================================================
rem  十面骰判定动画样品工坊（2d10 黑金沙龙版）
rem  双击即可直接运行预览。
rem ============================================================
"C:\Users\Administrator\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --path "%~dp0." dice_studio.tscn
if errorlevel 1 pause
