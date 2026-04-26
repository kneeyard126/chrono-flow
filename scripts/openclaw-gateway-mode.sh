#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-status}"

if ! command -v openclaw >/dev/null 2>&1; then
  echo "openclaw CLI not found"
  exit 1
fi

case "$MODE" in
  status)
    openclaw gateway status
    ;;
  loopback)
    openclaw config set gateway.bind loopback
    openclaw config set gateway.http.endpoints.responses.enabled true
    openclaw gateway restart
    openclaw gateway status
    ;;
  lan)
    openclaw config set gateway.bind lan
    openclaw config set gateway.http.endpoints.responses.enabled true
    openclaw gateway restart
    openclaw gateway status
    ;;
  tailnet)
    if ! command -v tailscale >/dev/null 2>&1; then
      echo "tailscale CLI not found"
      echo "Install Tailscale first, then run: $0 tailnet"
      exit 1
    fi
    openclaw config set gateway.bind tailnet
    openclaw config set gateway.http.endpoints.responses.enabled true
    openclaw gateway restart
    openclaw gateway status
    echo
    echo "Tailnet IPv4:"
    tailscale ip -4 || true
    ;;
  *)
    echo "Usage: $0 [status|loopback|lan|tailnet]"
    exit 1
    ;;
esac
