#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)/.tailscale-userspace"
SOCKET="$ROOT/tailscaled.sock"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

STATUS_JSON="$(tailscale --socket "$SOCKET" status --json)"
SERVE_JSON="$(tailscale --socket "$SOCKET" serve status --json)"

STATUS_JSON="$STATUS_JSON" SERVE_JSON="$SERVE_JSON" SCRIPT_DIR="$SCRIPT_DIR" python3 - <<'PY'
import json, os, sys

data = json.loads(os.environ["STATUS_JSON"])
serve = json.loads(os.environ["SERVE_JSON"])
backend = data.get("BackendState", "unknown")
auth = data.get("AuthURL", "")
dns = ((data.get("Self", {}) or {}).get("DNSName", "") or "").rstrip(".")

if backend == "NeedsLogin":
    print("Tailscale login required")
    if auth:
        print(auth)
    raise SystemExit(1)

if not dns:
    print("No DNS name available yet")
    raise SystemExit(1)

if not serve:
    print("Tailscale Serve is not configured for OpenClaw yet")
    print(f"Run: bash '{os.environ['SCRIPT_DIR']}/tailscale-serve-openclaw.sh'")
    raise SystemExit(1)

print(f"https://{dns}")
PY
