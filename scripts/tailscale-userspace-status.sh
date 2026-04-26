#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)/.tailscale-userspace"
SOCKET="$ROOT/tailscaled.sock"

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

echo "Backend state: $BACKEND_STATE"

if [ -n "$AUTH_URL" ]; then
  echo "Log in at: $AUTH_URL"
fi

if [ -n "$DNS_NAME" ]; then
  echo "DNS name: $DNS_NAME"
fi

if [ "$BACKEND_STATE" = "NeedsLogin" ]; then
  echo
  echo "userspace tailscaled is not logged in yet"
  exit 1
fi

echo
echo "Tailnet IPv4:"
tailscale --socket "$SOCKET" ip -4 || true

echo
echo "Serve status:"
tailscale --socket "$SOCKET" serve status || true
