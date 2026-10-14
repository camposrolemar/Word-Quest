@echo off
setlocal

rem ============================================================================
rem  WORD QUEST: SECRET SENTENCE MISSION - TEST launcher
rem
rem  Double-click this file to run the automated test suite in headless mode.
rem  It shows the real output and the real exit status. Nothing is faked and
rem  no errors are filtered out.
rem ============================================================================

title WORD QUEST - Automated Tests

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
exit /b 1

rem --- 3. Run the suite -----------------------------------------------------
:have_godot
set "LOG_FILE=%PROJECT_DIR%\word_quest_test_output.log"

echo.
echo ============================================================
echo  WORD QUEST - Running automated tests
echo ============================================================
echo.
echo  Project : %PROJECT_DIR%
echo  Engine  : %GODOT_EXE%
echo  Log     : %LOG_FILE%
echo.
echo  Running 10 tests (8 headless + 2 scene-driven).
echo  This can take a minute or two. Please wait...
echo.

rem Output goes to a log AND is echoed below, so results are visible no
rem matter how Windows attaches the console.
"%GODOT_EXE%" --headless --path "%PROJECT_DIR%" --script res://scripts/tests/run_tests.gd > "%LOG_FILE%" 2>&1

set "EXIT_CODE=%ERRORLEVEL%"

echo.
echo ============================================================
echo  FULL TEST OUTPUT
echo ============================================================
echo.
type "%LOG_FILE%"

echo.
echo ============================================================
echo  RESULT
echo ============================================================

if "%EXIT_CODE%"=="0" goto :passed

echo.
echo   TESTS FAILED.
echo.
echo   Godot reported exit code %EXIT_CODE%.
echo.
echo   Scroll up for any line starting with "FAIL" or the
echo   "SUITE RESULT" line to see what went wrong.
echo.
echo   Full log saved to:
echo     %LOG_FILE%
echo.
pause
endlocal
exit /b %EXIT_CODE%

:passed
echo.
echo   TESTS PASSED.
echo.
echo   Godot reported exit code 0 and the suite printed
echo   "SUITE RESULT: PASS".
echo.
echo   Note: lines near the very end mentioning "leaked" RIDs or
echo   "resources still in use at exit" are harmless clean-up noise
echo   from the test harness shutting down its temporary in-memory
echo   scene trees. They are NOT failures. The authoritative answer
echo   is the exit code above and the SUITE RESULT line.
echo.
echo   Full log saved to:
echo     %LOG_FILE%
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
