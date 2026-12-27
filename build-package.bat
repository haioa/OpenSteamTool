@echo off
setlocal EnableExtensions

REM ===========================================================================
REM OpenSteamTool package script (ASCII-only for cmd.exe compatibility)
REM
REM Packs already-built DLLs from build\Release and build\Debug; does NOT build.
REM
REM Usage:
REM   build-package.bat 1.6.0
REM   Running without arguments will prompt for the tag.
REM
REM Output (default: dist\ next to this script, override with OUT_DIR):
REM   OpenSteamTool-<tag>-Release.zip  (dwmapi.dll, OpenSteamTool.dll, xinput1_4.dll)
REM   OpenSteamTool-<tag>-Debug.zip    (same 3 DLLs from build\Debug)
REM ===========================================================================

cd /d "%~dp0"

if "%~1"=="" (
    set /p "TAG=Enter tag (e.g. 1.6.0): "
) else (
    set "TAG=%~1"
)
if not defined TAG (
    echo [ERROR] Tag is empty.
    exit /b 1
)

if not defined OUT_DIR set "OUT_DIR=%~dp0dist"

echo [INFO] Tag: %TAG%
echo [INFO] Output dir: %OUT_DIR%

if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"
if errorlevel 1 goto :fail

set "DLLS=dwmapi.dll OpenSteamTool.dll xinput1_4.dll"
set "TAR=%SystemRoot%\System32\tar.exe"
if not exist "%TAR%" set "TAR=tar.exe"

call :pack Release "%OUT_DIR%\OpenSteamTool-%TAG%-Release.zip"
if errorlevel 1 goto :fail

call :pack Debug "%OUT_DIR%\OpenSteamTool-%TAG%-Debug.zip"
if errorlevel 1 goto :fail

echo [OK] Packages created:
echo      %OUT_DIR%\OpenSteamTool-%TAG%-Release.zip
echo      %OUT_DIR%\OpenSteamTool-%TAG%-Debug.zip
exit /b 0

:pack
set "CFG=%~1"
set "ZIP=%~2"
for %%F in (%DLLS%) do if not exist "build\%CFG%\%%F" (
    echo [ERROR] Missing build\%CFG%\%%F
    exit /b 1
)
echo [INFO] Packing %ZIP% ...
if exist "%ZIP%" del /f /q "%ZIP%"
"%TAR%" -a -cf "%ZIP%" -C "%CD%\build\%CFG%" %DLLS%
if errorlevel 1 (
    echo [ERROR] Failed to create %ZIP%
    exit /b 1
)
exit /b 0

:fail
echo [ERROR] Package failed.
exit /b 1
