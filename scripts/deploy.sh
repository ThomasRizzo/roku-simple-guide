#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ZIP_PATH="$ROOT_DIR/dist/roku-simple-guide.zip"

if [[ -z "${ROKU_IP:-}" || -z "${ROKU_PASS:-}" ]]; then
  echo "Usage: ROKU_IP=192.168.1.42 ROKU_PASS=yourdevpass bash $0" >&2
  exit 1
fi

bash "$SCRIPT_DIR/package.sh"

echo "Sideloading $ZIP_PATH to http://$ROKU_IP/plugin_install ..."
RESPONSE="$(curl -sS --max-time 30 --digest -u "rokudev:$ROKU_PASS" \
  -F "mysubmit=Install" \
  -F "archive=@$ZIP_PATH" \
  "http://$ROKU_IP/plugin_install")"

if echo "$RESPONSE" | grep -Eqi "Install Success|Identical to previous version"; then
  echo "Sideload succeeded on $ROKU_IP."
else
  echo "Sideload may have failed. Roku response excerpt:" >&2
  echo "$RESPONSE" | tr '\n' ' ' | cut -c1-400 >&2
  echo "" >&2
  exit 1
fi
