@echo off
setlocal
rem ============================================================
rem  Reset save - delete profile.json (bank / collection / deck /
rem  pawn shop / run-in-progress). Settings are kept.
rem  Double-click this file. It asks before deleting anything.
rem ============================================================
title 下注 - 重置存档
set "SAVE_DIR=%APPDATA%\Godot\app_userdata\下注"

echo.
echo  下注 · 重置存档
echo  ---------------------------------------------
echo  这会删除你的进度：银行金币、卡牌收藏、卡组、当铺、续跑点。
echo  设置（音量 / 速度 / 界面缩放）保留。
echo.

if not exist "%SAVE_DIR%\profile.json" (
    echo  当前没有存档文件，已经是干净的。
    echo.
    pause
    exit /b 0
)

echo  存档目录：%SAVE_DIR%
echo.
set /p CONFIRM=确定重置吗？输入 y 回车，其它任意键取消：
if /i not "%CONFIRM%"=="y" (
    echo.
    echo  已取消，什么都没改。
    pause
    exit /b 0
)

if exist "%SAVE_DIR%\profile.json.bak" del /q "%SAVE_DIR%\profile.json.bak"
del /q "%SAVE_DIR%\profile.json"
echo.
if exist "%SAVE_DIR%\profile.json" (
    echo  删除失败：文件可能正被游戏占用，先关掉游戏再试一次。
) else (
    echo  已重置。下次打开游戏会从空银行开始。
)
echo.
pause
