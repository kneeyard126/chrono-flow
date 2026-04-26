#!/usr/bin/env bash
set -euo pipefail

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 not found"
  exit 1
fi

eval "$(
python3 - <<'PY'
import json
from pathlib import Path
import subprocess

cfg = json.loads(Path.home().joinpath(".openclaw/openclaw.json").read_text())
gateway = cfg.get("gateway", {})
http_cfg = gateway.get("http", {}).get("endpoints", {}).get("responses", {})
agents = cfg.get("agents", {}).get("list", [])

agent_ids = [agent.get("id") for agent in agents if agent.get("id")]
recommended_agent = "chronoflow" if "chronoflow" in agent_ids else (agent_ids[0] if agent_ids else "main")
token_present = "yes" if gateway.get("auth", {}).get("token") else "no"
responses_enabled = "yes" if http_cfg.get("enabled") else "no"
bind_mode = "unknown"
port = "18789"

try:
    status = subprocess.run(
        ["openclaw", "gateway", "status", "--json", "--no-probe"],
        capture_output=True,
        text=True,
        check=True,
    )
    gateway_status = json.loads(status.stdout)
    bind_mode = (gateway_status.get("gateway", {}) or {}).get("bindMode") or bind_mode
    port = str((gateway_status.get("gateway", {}) or {}).get("port") or port)
except Exception:
    pass

print(f'PORT="{port}"')
print(f'BIND_MODE="{bind_mode}"')
print(f'TOKEN_PRESENT="{token_present}"')
print(f'RESPONSES_ENABLED="{responses_enabled}"')
print(f'RECOMMENDED_AGENT="{recommended_agent}"')
PY
)"

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LAN_IPS="$(ifconfig | awk '/inet / {print $2}' | grep -v '^127\.' | sort -u | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
TAILSCALE_SOCKET="$ROOT_DIR/.tailscale-userspace/tailscaled.sock"
SYSTEM_TAILSCALE_IPS="$(ifconfig | awk '/inet 100\\./ {print $2}' | sort -u | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
TAILNET_STATE=""
TAILNET_DNS=""
TAILNET_IPS=""
TAILNET_SERVE_READY="no"

if command -v tailscale >/dev/null 2>&1 && [ -S "$TAILSCALE_SOCKET" ]; then
  STATUS_JSON="$(tailscale --socket "$TAILSCALE_SOCKET" status --json 2>/dev/null || true)"
  SERVE_JSON="$(tailscale --socket "$TAILSCALE_SOCKET" serve status --json 2>/dev/null || true)"

  if [ -n "$STATUS_JSON" ]; then
    eval "$(
    STATUS_JSON="$STATUS_JSON" SERVE_JSON="$SERVE_JSON" python3 - <<'PY'
import json
import os

status = json.loads(os.environ["STATUS_JSON"])
serve = json.loads(os.environ.get("SERVE_JSON") or "{}")
self_data = status.get("Self", {}) or {}

backend = status.get("BackendState", "unknown")
dns = (self_data.get("DNSName", "") or "").rstrip(".")
ips = " ".join(self_data.get("TailscaleIPs", []) or status.get("TailscaleIPs", []) or [])
serve_ready = "yes" if serve else "no"

print(f'TAILNET_STATE="{backend}"')
print(f'TAILNET_DNS="{dns}"')
print(f'TAILNET_IPS="{ips}"')
print(f'TAILNET_SERVE_READY="{serve_ready}"')
PY
    )"
  fi
fi

echo "Chrono Flow app settings"
echo
echo "Recommended agent: $RECOMMENDED_AGENT"
echo "Gateway token present: $TOKEN_PRESENT"
echo "Responses endpoint enabled: $RESPONSES_ENABLED"
echo "Default port: $PORT"
echo "Gateway bind mode: $BIND_MODE"
echo
echo "Candidate Gateway URLs:"
echo "- Loopback: http://127.0.0.1:$PORT"

if [ "$BIND_MODE" = "lan" ] && [ -n "$LAN_IPS" ]; then
  for ip in $LAN_IPS; do
    echo "- LAN/VPN: http://$ip:$PORT"
  done
fi

if [ "$TAILNET_SERVE_READY" = "yes" ] && [ -n "$TAILNET_DNS" ]; then
  echo "- Tailnet HTTPS: https://$TAILNET_DNS"
fi

if [ "$BIND_MODE" = "lan" ] && [ -n "$SYSTEM_TAILSCALE_IPS" ]; then
  for ip in $SYSTEM_TAILSCALE_IPS; do
    echo "- Tailnet IP: http://$ip:$PORT"
  done
fi

echo
echo "For the app:"
echo "- AI source: OpenClaw Gateway"
echo "- Agent ID: $RECOMMENDED_AGENT"
echo "- Token: use gateway.auth.token from ~/.openclaw/openclaw.json"
echo "- Path: /v1/responses"

if [ "$BIND_MODE" = "loopback" ]; then
  echo
  echo "Current note:"
  echo "- OpenClaw Gateway is still loopback-only, so LAN/VPN raw IPs are not active yet."
fi

if [ -n "$TAILNET_STATE" ]; then
  echo
  echo "Tailscale userspace:"
  echo "- State: $TAILNET_STATE"
  if [ -n "$TAILNET_DNS" ]; then
    echo "- DNS: $TAILNET_DNS"
  fi
  if [ -n "$TAILNET_IPS" ]; then
    echo "- Tailnet IPs: $TAILNET_IPS"
  fi
  if [ "$TAILNET_SERVE_READY" = "yes" ]; then
    echo "- Serve: ready"
  else
    echo "- Serve: not configured yet"
    echo "- Next step: bash '$SCRIPT_DIR/tailscale-serve-openclaw.sh'"
  fi
fi

if [ -n "$SYSTEM_TAILSCALE_IPS" ]; then
  echo
  echo "System Tailscale:"
  echo "- Connected tailnet IPs: $SYSTEM_TAILSCALE_IPS"
  if [ "$BIND_MODE" = "lan" ]; then
    echo "- Recommended private URL: http://$(echo "$SYSTEM_TAILSCALE_IPS" | awk '{print $1}'):$PORT"
  fi
fi
