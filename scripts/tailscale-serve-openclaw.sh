#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)/.tailscale-userspace"
SOCKET="$ROOT/tailscaled.sock"
TARGET="${1:-http://127.0.0.1:18789}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

bash "$SCRIPT_DIR/tailscale-userspace-start.sh"

STATUS_JSON="$(tailscale --socket "$SOCKET" status --json)"
BACKEND_STATE="$(
STATUS_JSON="$STATUS_JSON" python3 - <<'PY'
import json, os
data = json.loads(os.environ["STATUS_JSON"])
print(data.get("BackendState", "unknown"))
PY
)"
AUTH_URL="$(
STATUS_JSON="$STATUS_JSON" python3 - <<'PY'
import json, os
data = json.loads(os.environ["STATUS_JSON"])
print(data.get("AuthURL", ""))
PY
)"
DNS_NAME="$(
STATUS_JSON="$STATUS_JSON" python3 - <<'PY'
import json, os
data = json.loads(os.environ["STATUS_JSON"])
print((data.get("Self", {}) or {}).get("DNSName", "").rstrip("."))
PY
)"

if [ "$BACKEND_STATE" = "NeedsLogin" ]; then
  echo "Tailscale login required"
  if [ -n "$AUTH_URL" ]; then
    echo "Open this URL first: $AUTH_URL"
  fi
  exit 1
fi

tailscale --socket "$SOCKET" serve --bg "$TARGET"
tailscale --socket "$SOCKET" serve status

if [ -n "$DNS_NAME" ]; then
  echo
  echo "Chrono Flow app Gateway URL:"
  echo "https://$DNS_NAME"
  echo "Chrono Flow app Responses endpoint:"
  echo "https://$DNS_NAME/v1/responses"
fi
