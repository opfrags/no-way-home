#!/usr/bin/env bash
set -euo pipefail
PROJ_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UPROJECT="$PROJ_DIR/NoWayHome.uproject"
IMPORT_SCRIPT="$PROJ_DIR/Tools/UE5Import/run_all_ue5_import.py"

UE_ROOT="${UE5_ROOT:-}"
for candidate in "$UE_ROOT" "/opt/UnrealEngine" "$HOME/UnrealEngine" "/usr/local/UnrealEngine"; do
  if [ -n "$candidate" ] && [ -x "$candidate/Engine/Binaries/Linux/UnrealEditor-Cmd" ]; then
    UE_ROOT="$candidate"
    break
  fi
done

if [ -z "$UE_ROOT" ]; then
  echo "[INFO] Set UE5_ROOT=/path/to/UnrealEngine (UE 5.4/5.5 Linux build) and re-run."
  exit 1
fi

if [ ! -f "$PROJ_DIR/Content/Maps/L_Harare_Persistent.umap" ]; then
  echo "[STEP 1/2] Importing 241 FBXs, 311 textures, 6 WAVs, 16 DataTables & building World Partition..."
  "$UE_ROOT/Engine/Binaries/Linux/UnrealEditor-Cmd" "$UPROJECT" \
    -run=pythonscript -script="$IMPORT_SCRIPT" -unattended -nop4 -nosplash -NullRHI
fi

echo "[STEP 2/2] Launching UnrealEditor..."
"$UE_ROOT/Engine/Binaries/Linux/UnrealEditor" "$UPROJECT"
