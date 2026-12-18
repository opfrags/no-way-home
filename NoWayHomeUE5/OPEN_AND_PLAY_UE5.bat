@echo off
setlocal
title No Way Home (Harare, Zimbabwe) — Unreal Engine 5.4/5.5 GPU Launcher
echo ========================================================================
echo   NO WAY HOME — HARARE, ZIMBABWE (Unreal Engine 5.4 / 5.5 GPU Edition)
echo ========================================================================
echo.

set "PROJ_DIR=%~dp0"
set "UPROJECT=%PROJ_DIR%NoWayHome.uproject"
set "IMPORT_SCRIPT=%PROJ_DIR%Tools\UE5Import\run_all_ue5_import.py"

set "UE_ROOT="
for %%V in (UE_5.5 UE_5.4) do (
    if exist "C:\Program Files\Epic Games\%%V\Engine\Binaries\Win64\UnrealEditor-Cmd.exe" (
        set "UE_ROOT=C:\Program Files\Epic Games\%%V"
        goto :FOUND_UE
    )
    if exist "D:\Program Files\Epic Games\%%V\Engine\Binaries\Win64\UnrealEditor-Cmd.exe" (
        set "UE_ROOT=D:\Program Files\Epic Games\%%V"
        goto :FOUND_UE
    )
)

echo [INFO] Could not auto-detect UE 5.4/5.5 in default Epic Games folders.
echo [INFO] Double-click NoWayHome.uproject to open in Unreal Engine, then run:
echo        Tools ^> Execute Python Script ^> Tools\UE5Import\run_all_ue5_import.py
pause
exit /b 1

:FOUND_UE
echo [OK] Found Unreal Engine at: %UE_ROOT%
echo.

if not exist "%PROJ_DIR%Content\Maps\L_Harare_Persistent.umap" (
    echo [STEP 1/2] First-time setup: Importing 241 FBXs, 311 PBR textures, 6 WAVs,
    echo            16 DataTables, and building L_Harare_Persistent.umap...
    echo.
    "%UE_ROOT%\Engine\Binaries\Win64\UnrealEditor-Cmd.exe" "%UPROJECT%" ^
        -run=pythonscript -script="%IMPORT_SCRIPT%" -unattended -nop4 -nosplash
    echo.
)

echo [STEP 2/2] Launching No Way Home in Unreal Engine Editor (Lumen + Nanite GPU)...
start "" "%UE_ROOT%\Engine\Binaries\Win64\UnrealEditor.exe" "%UPROJECT%"
exit /b 0
