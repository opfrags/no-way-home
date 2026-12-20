#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJ="$SCRIPT_DIR/FirstMissionPlayableScene.uproject"
if [[ "$OSTYPE" == "darwin"* ]]; then
  open "$PROJ"
else
  xdg-open "$PROJ"
fi
