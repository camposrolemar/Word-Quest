@echo off
setlocal

rem ============================================================================
rem  WORD QUEST: SECRET SENTENCE MISSION - PLAY launcher
rem
rem  Double-click this file to play the game. It runs the already-built project
rem  in normal game mode (NOT the Godot editor) and opens the game window.
rem ============================================================================

title WORD QUEST - Play

rem --- 1. Project folder (%~dp0 is this file's own folder) -----------------
set "PROJECT_DIR=%~dp0"
if "%PROJECT_DIR:~-1%"=="\" set "PROJECT_DIR=%PROJECT_DIR:~0,-1%"

if not exist "%PROJECT_DIR%\project.godot" goto :no_project

rem --- 2. Locate the Godot executable --------------------------------------
set "GODOT_EXE=C:\dev\godot\Godot.exe"
if exist "%GODOT_EXE%" goto :have_godot

for /f "delims=" %%G in ('where Godot.exe 2^>nul') do set "GODOT_EXE=%%G"
if exist "%GODOT_EXE%" goto :have_godot

echo.
echo ============================================================
echo  ERROR: Godot could not be found.
echo ============================================================
echo.
echo  This launcher expects Godot 4.7.2 at:
echo      C:\dev\godot\Godot.exe
echo.
echo  That file is missing, and Godot was not found on the PATH.
echo.
echo  WHAT TO DO:
echo    1. Check that C:\dev\godot\ still exists.
echo    2. If you moved Godot, edit this .bat file and update the
echo       GODOT_EXE path near the top to the new location.
echo    3. Or open C:\Maglambing-Word-Quest\project.godot in the
echo       Godot editor and press F5.
echo.
pause
endlocal
exit /b 1

rem --- 3. Launch the game ---------------------------------------------------
:have_godot
echo.
echo ============================================================
echo  WORD QUEST: SECRET SENTENCE MISSION
echo ============================================================
echo.
echo  Project : %PROJECT_DIR%
echo  Engine  : %GODOT_EXE%
echo.
echo  Starting the game. This may take a few seconds.
echo  The game opens in its own window.
echo.

start "" "%GODOT_EXE%" --path "%PROJECT_DIR%"

rem Give the window a moment to appear before returning to Explorer.
timeout /t 5 /nobreak >nul

echo ============================================================
echo  The game window should now be open and playing.
echo.
echo  CONTROLS
echo    Move      : WASD keys or the arrow keys
echo    Touch     : on-screen stick, bottom-left corner (Android)
echo    Interact  : SPACE or ENTER when you reach a place
echo    Exit      : close the game window
echo.
echo  If no window appeared, double-click TEST_WORD_QUEST.bat to
echo  check the project is healthy.
echo ============================================================
echo.
pause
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
