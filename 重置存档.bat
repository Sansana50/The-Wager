@echo off
setlocal enabledelayedexpansion
rem ============================================================
rem  Reset save - delete profile.json (bank / collection / deck /
rem  pawn shop / run-in-progress). Settings are kept.
rem  The save folder is found by scanning Godot's userdata dir,
rem  so this file is pure ASCII and safe under any code page.
rem ============================================================
set "SAVE_DIR="
for /d %%d in ("%APPDATA%\Godot\app_userdata\*") do (
    if exist "%%d\profile.json" if exist "%%d\card_overrides.cfg" set "SAVE_DIR=%%d"
)

if not defined SAVE_DIR (
    echo No save file found - already clean.
    echo.
    pause
    exit /b 0
)

echo.
echo  ===== Reset Save =====
echo.
echo  This deletes your progress: bank gold, card collection,
echo  decks, pawn shop and the run in progress.
echo  Settings (volume / speed / UI scale) are kept.
echo.
echo  Save folder: !SAVE_DIR!
echo.
set /p CONFIRM=Type y then Enter to reset, anything else cancels: 
if /i not "!CONFIRM!"=="y" (
    echo.
    echo  Cancelled - nothing was changed.
    pause
    exit /b 0
)

if exist "!SAVE_DIR!\profile.json.bak" del /q "!SAVE_DIR!\profile.json.bak"
del /q "!SAVE_DIR!\profile.json"
echo.
if exist "!SAVE_DIR!\profile.json" (
    echo  Delete failed - close the game first, then try again.
) else (
    echo  Done. Next launch starts from an empty bank.
)
echo.
pause
