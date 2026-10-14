@echo off
setlocal

rem ============================================================================
rem  WORD QUEST: SECRET SENTENCE MISSION - GODOT EDITOR launcher
rem
rem  Ise-open nito ang Godot EDITOR (hindi ang game) at i-aattach ang
rem  existing WORD QUEST project. Pagkatapos, pindutin ang F5 para patakbuhin
rem  ang laro mula mismo sa editor.
rem ============================================================================

title WORD QUEST - Godot Editor

rem --- 1. Project folder (%~dp0 is this file's own folder) -----------------
set "PROJECT_DIR=%~dp0"
if "%PROJECT_DIR:~-1%"=="\" set "PROJECT_DIR=%PROJECT_DIR:~0,-1%"

if not exist "%PROJECT_DIR%\project.godot" goto :no_project

rem --- 2. Locate the Godot EDITOR executable -------------------------------
set "GODOT_EXE=C:\dev\godot\Godot.exe"
if exist "%GODOT_EXE%" goto :have_godot

for /f "delims=" %%G in ('where Godot.exe 2^>nul') do set "GODOT_EXE=%%G"
if exist "%GODOT_EXE%" goto :have_godot

echo.
echo ============================================================
echo  ERROR: Godot Editor could not be found.
echo ============================================================
echo.
echo  This launcher expects the Godot EDITOR at:
echo      C:\dev\godot\Godot.exe
echo.
echo  That file is missing, and Godot was not found on the PATH.
echo.
echo  WHAT TO DO:
echo    1. Check that C:\dev\godot\ still exists.
echo    2. If you moved Godot, edit this .bat file and update the
echo       GODOT_EXE path near the top.
echo    3. Or open the Godot Project Manager, click Import, and
echo       select:
echo         %PROJECT_DIR%\project.godot
echo.
pause
endlocal
exit /b 1

rem --- 3. Open the Godot Editor with this project --------------------------
:have_godot
echo.
echo  Opening the Godot Editor with the WORD QUEST project...
echo    Project : %PROJECT_DIR%
echo    Engine  : %GODOT_EXE%
echo.
echo  Once the editor is open, press F5 to play the game.
echo.

rem --editor makes Godot start the EDITOR instead of running the scene.
start "" "%GODOT_EXE%" --editor --path "%PROJECT_DIR%"

rem No pause on success: the editor has its own window, so this console closes
rem straight away. Errors above keep the window open via pause.
endlocal
exit /b 0

:no_project
echo.
echo ============================================================
echo  ERROR: project.godot was not found.
echo ============================================================
echo.
echo  Expected it at:
echo      %PROJECT_DIR%\project.godot
echo.
echo  This launcher must stay in the WORD QUEST project folder,
echo  next to project.godot.
echo.
pause
endlocal
exit /b 1
