#!/usr/bin/env bash
set -euo pipefail
PROJ_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UPROJECT="$PROJ_DIR/NoWayHome.uproject"
REBUILD_PY="$PROJ_DIR/Tools/UE5Import/rebuild_harare_map.py"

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

echo "[1/2] Fixing foliage materials and rebuilding clean Harare CBD map (L_Harare_Persistent)..."
"$UE_ROOT/Engine/Binaries/Linux/UnrealEditor-Cmd" "$UPROJECT" \
  -run=pythonscript -script="$REBUILD_PY" -unattended -nop4 -nosplash -NullRHI

echo "[2/2] Done! Launch UnrealEditor with:"
echo "      \"$UE_ROOT/Engine/Binaries/Linux/UnrealEditor\" \"$UPROJECT\""
