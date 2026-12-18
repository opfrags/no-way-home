#!/usr/bin/env bash
set -euo pipefail

# Downloads, reassembles, verifies (SHA-256), and extracts the complete
# 588.10 MB No Way Home UE5.4/5.5 binary asset bundle from GitHub Release v1.0.0-ue5-harare.

RELEASE_BASE="https://github.com/opfrags/no-way-home/releases/download/v1.0.0-ue5-harare"
ZIP_NAME="NoWayHomeUE5_v1.0_Complete_GPU_Project.zip"
EXPECTED_SHA256="5fed2ad2ef266f1245663b2c628c901af59f9e6fbfc7d3434e1b97ba94bbe6ef"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJ_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(cd "$PROJ_DIR/.." && pwd)"
WORK_DIR="${NWH_DL_DIR:-$REPO_ROOT/.nwh_release_dl}"

mkdir -p "$WORK_DIR"
cd "$WORK_DIR"

echo "[1/4] Downloading 89 binary parts (~588.10 MB) from GitHub Release v1.0.0-ue5-harare..."
seq -w 0 88 | xargs -P 8 -I {} bash -c '
  p="{}"
  f="'"$ZIP_NAME"'.part$p"
  if [ ! -f "$f" ]; then
    curl -fSL --retry 3 --retry-delay 2 -o "$f.tmp" "'"$RELEASE_BASE"'/$f" && mv "$f.tmp" "$f"
  fi
'

echo "[2/4] Reassembling $ZIP_NAME..."
cat "${ZIP_NAME}".part[0-8][0-9] > "$ZIP_NAME"

echo "[3/4] Verifying SHA-256 checksum..."
if command -v sha256sum >/dev/null 2>&1; then
  echo "$EXPECTED_SHA256  $ZIP_NAME" | sha256sum -c -
elif command -v shasum >/dev/null 2>&1; then
  echo "$EXPECTED_SHA256  $ZIP_NAME" | shasum -a 256 -c -
else
  echo "[WARN] No sha256sum/shasum found; skipping checksum verification."
fi

echo "[4/4] Extracting 622 project files (241 FBX, 311 textures, 6 WAV, 16 DataTables)..."
FIRST_ENTRY="$(unzip -Z1 "$ZIP_NAME" | head -n 1)"
if [[ "$FIRST_ENTRY" == NoWayHomeUE5/* ]]; then
  unzip -o "$ZIP_NAME" -d "$REPO_ROOT"
else
  unzip -o "$ZIP_NAME" -d "$PROJ_DIR"
fi

chmod +x "$PROJ_DIR/OPEN_AND_PLAY_UE5.sh" 2>/dev/null || true
echo "[DONE] Complete No Way Home UE5 project extracted to: $PROJ_DIR"
echo "       Clean up temporary chunks with: rm -rf \"$WORK_DIR\""
