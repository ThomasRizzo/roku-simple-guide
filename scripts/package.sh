#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
ZIP_PATH="$DIST_DIR/roku-simple-guide.zip"

REQUIRED_IMAGES=(
  "images/channel-poster_hd.png"
  "images/channel-poster_fhd.png"
  "images/splash_hd.png"
  "images/splash_fhd.png"
)

missing_img=0
for img in "${REQUIRED_IMAGES[@]}"; do
  if [[ ! -f "$ROOT_DIR/$img" ]]; then
    missing_img=1
    break
  fi
done

if [[ "$missing_img" -eq 1 ]]; then
  echo "Generating missing PNG assets..."
  python3 "$ROOT_DIR/scripts/generate_assets.py"
fi

mkdir -p "$DIST_DIR"
rm -f "$ZIP_PATH"

python3 - "$ROOT_DIR" "$ZIP_PATH" <<'PY'
import sys
import zipfile
from pathlib import Path

root = Path(sys.argv[1])
zip_path = Path(sys.argv[2])
include_paths = ["manifest", "source", "components", "config", "images"]

with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
    for rel in include_paths:
        target = root / rel
        if target.is_file():
            zf.write(target, arcname=rel)
        elif target.is_dir():
            for path in sorted(target.rglob("*")):
                if path.is_file() and not path.name.startswith("."):
                    zf.write(path, arcname=path.relative_to(root).as_posix())
PY

echo "Packaged $ZIP_PATH"
