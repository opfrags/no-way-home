@echo off
setlocal enabledelayedexpansion
set "PROJ_DIR=%~dp0"
set "UPROJECT=%PROJ_DIR%NoWayHome.uproject"
set "REBUILD_PY=%PROJ_DIR%Tools\UE5Import\rebuild_harare_map.py"

set "UE_ROOT="
for %%V in (5.5 5.4) do (
  if exist "C:\Program Files\Epic Games\UE_%%V\Engine\Binaries\Win64\UnrealEditor-Cmd.exe" (
    set "UE_ROOT=C:\Program Files\Epic Games\UE_%%V"
    goto :found_ue
  )
)

:found_ue
if "%UE_ROOT%"=="" (
  echo [ERROR] Could not find Unreal Engine 5.4 or 5.5 in C:\Program Files\Epic Games\
  echo         Set UE5_ROOT or install UE 5.4/5.5 via Epic Games Launcher.
  pause
  exit /b 1
)

echo [1/2] Fixing foliage materials and rebuilding clean Harare CBD map (L_Harare_Persistent)...
"%UE_ROOT%\Engine\Binaries\Win64\UnrealEditor-Cmd.exe" "%UPROJECT%" -run=pythonscript -script="%REBUILD_PY%" -unattended -nop4 -nosplash -NullRHI
if errorlevel 1 (
  echo [ERROR] Rebuild script failed. Check Saved\Logs for details.
  pause
  exit /b 1
)

echo [2/2] Launching Unreal Editor into clean L_Harare_Persistent...
start "" "%UE_ROOT%\Engine\Binaries\Win64\UnrealEditor.exe" "%UPROJECT%"
endlocal
