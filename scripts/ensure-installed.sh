#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -z "${ROKU_IP:-}" || -z "${ROKU_PASS:-}" ]]; then
  echo "Usage: ROKU_IP=192.168.1.42 ROKU_PASS=yourdevpass bash $0" >&2
  exit 1
fi

APPS_XML="$(curl -fsS --max-time 5 "http://$ROKU_IP:8060/query/apps")" || {
  echo "Roku TV at $ROKU_IP:8060 is unreachable (asleep or offline); skipping check." >&2
  exit 1
}

if echo "$APPS_XML" | grep -q 'id="dev"'; then
  echo "Sideloaded dev channel is already installed on $ROKU_IP; skipping upload."
  exit 0
fi

echo "Sideloaded dev channel not found on $ROKU_IP; re-deploying..."
bash "$SCRIPT_DIR/deploy.sh"
