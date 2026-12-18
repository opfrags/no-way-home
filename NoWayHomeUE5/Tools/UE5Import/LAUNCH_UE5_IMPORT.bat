@echo off
setlocal enabledelayedexpansion

echo ========================================================================
echo   NO WAY HOME (HARARE, ZIMBABWE) - UE 5.4 / 5.5 ONE-CLICK AUTO-IMPORTER
echo ========================================================================

set "SCRIPT_DIR=%~dp0"
for %%I in ("%SCRIPT_DIR%..\..") do set "PROJECT_DIR=%%~fI"
set "UPROJECT=%PROJECT_DIR%\NoWayHome.uproject"
set "PY_RUNNER=%SCRIPT_DIR%run_all_ue5_import.py"

if not exist "%UPROJECT%" (
    echo [ERROR] Could not find NoWayHome.uproject at: %UPROJECT%
    exit /b 1
)

set "UE_EDITOR="
if defined UE5_ENGINE_DIR (
    if exist "%UE5_ENGINE_DIR%\Binaries\Win64\UnrealEditor-Cmd.exe" (
        set "UE_EDITOR=%UE5_ENGINE_DIR%\Binaries\Win64\UnrealEditor-Cmd.exe"
    )
)

if not defined UE_EDITOR (
    for %%V in (UE_5.5 UE_5.4) do (
        if exist "C:\Program Files\Epic Games\%%V\Engine\Binaries\Win64\UnrealEditor-Cmd.exe" (
            set "UE_EDITOR=C:\Program Files\Epic Games\%%V\Engine\Binaries\Win64\UnrealEditor-Cmd.exe"
            goto :found_ue
        )
    )
)

:found_ue
if not defined UE_EDITOR (
    echo [ERROR] UnrealEditor-Cmd.exe not found in standard Epic Games folders.
    echo         Set UE5_ENGINE_DIR to your Engine folder and re-run.
    exit /b 1
)

echo [INFO] Engine:  %UE_EDITOR%
echo [INFO] Project: %UPROJECT%
echo [INFO] Script:  %PY_RUNNER%
echo.

"%UE_EDITOR%" "%UPROJECT%" -ExecutePythonScript="%PY_RUNNER%" -stdout -FullStdOutLogOutput -unattended -nop4 -nosplash
set "EXIT_CODE=%ERRORLEVEL%"

echo.
if "%EXIT_CODE%"=="0" (
    echo [SUCCESS] No Way Home UE5 auto-import completed with 0 errors!
    echo           Report: %SCRIPT_DIR%ue5_import_report.json
) else (
    echo [FAILED] UE5 auto-import exited with code %EXIT_CODE%.
    echo          Check Saved\Logs\NoWayHome.log and %SCRIPT_DIR%ue5_import_report.json
)

exit /b %EXIT_CODE%
