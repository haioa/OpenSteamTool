@echo off
setlocal EnableExtensions

REM ===========================================================================
REM OpenSteamTool build and package script (ASCII-only for cmd.exe compatibility)
REM
REM Usage:
REM   Run from a Visual Studio Developer PowerShell / x64 Native Tools Command Prompt:
REM     build-package.bat 1.6.0
REM   Running without arguments will prompt for the tag.
REM
REM Output (default: dist\ next to this script, override with OUT_DIR):
REM   OpenSteamTool-<tag>-Release.zip  (dwmapi.dll, OpenSteamTool.dll, xinput1_4.dll)
REM   OpenSteamTool-<tag>-Debug.zip    (same 3 DLLs, Debug build)
REM
REM Optional environment variables:
REM   GENERATOR  CMake generator (default: auto-detect, same as build.bat)
REM   OUT_DIR    Output directory for the zip files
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

REM Require MSVC developer environment
where cl.exe >nul 2>nul
if errorlevel 1 (
    echo [ERROR] cl.exe not found. Open Visual Studio Developer PowerShell
    echo         or x64 Native Tools Command Prompt, then run this script.
    exit /b 1
)

REM Same generator auto-detection as build.bat
if not defined GENERATOR (
    where ninja >nul 2>nul
    if not errorlevel 1 (
        set "GENERATOR=Ninja Multi-Config"
    ) else (
        set "GENERATOR=Visual Studio 17 2022"
    )
)
echo [INFO] Generator: %GENERATOR%

echo "%GENERATOR%" | findstr /I /C:"Visual Studio" >nul
if not errorlevel 1 (
    cmake -S src -B build -G "%GENERATOR%" -A x64 -DOPENSTEAMTOOL_VERSION="%TAG%" -DCMAKE_CXX_FLAGS="/EHsc"
) else (
    cmake -S src -B build -G "%GENERATOR%" -DOPENSTEAMTOOL_VERSION="%TAG%" -DCMAKE_CXX_FLAGS="/EHsc"
)
if errorlevel 1 goto :fail

echo [INFO] Building Release...
cmake --build build --config Release
if errorlevel 1 goto :fail

echo [INFO] Building Debug...
cmake --build build --config Debug
if errorlevel 1 goto :fail

if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"
if errorlevel 1 goto :fail

set "DLLS=dwmapi.dll OpenSteamTool.dll xinput1_4.dll"
set "ZIP_RELEASE=%OUT_DIR%\OpenSteamTool-%TAG%-Release.zip"
set "ZIP_DEBUG=%OUT_DIR%\OpenSteamTool-%TAG%-Debug.zip"

if exist "%ZIP_RELEASE%" del /f /q "%ZIP_RELEASE%"
if exist "%ZIP_DEBUG%" del /f /q "%ZIP_DEBUG%"

echo [INFO] Packing %ZIP_RELEASE% ...
tar.exe -a -cf "%ZIP_RELEASE%" -C "build\Release" %DLLS%
if errorlevel 1 goto :fail

echo [INFO] Packing %ZIP_DEBUG% ...
tar.exe -a -cf "%ZIP_DEBUG%" -C "build\Debug" %DLLS%
if errorlevel 1 goto :fail

echo [OK] Build and package completed:
echo      %ZIP_RELEASE%
echo      %ZIP_DEBUG%
exit /b 0

:fail
echo [ERROR] Build or package failed.
exit /b 1
