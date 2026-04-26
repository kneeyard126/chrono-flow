#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)/.tailscale-userspace"
SOCKET="$ROOT/tailscaled.sock"
STATE="$ROOT/tailscaled.state"
LOG="$ROOT/tailscaled.log"
PIDFILE="$ROOT/tailscaled.pid"

mkdir -p "$ROOT"

status_output="$(
  tailscale --socket "$SOCKET" status 2>&1 || true
)"

if [ -S "$SOCKET" ] && [ -n "$status_output" ] && [[ "$status_output" != *"failed to connect"* ]]; then
  echo "tailscaled userspace daemon already running"
  echo "socket: $SOCKET"
  exit 0
fi

nohup tailscaled \
  --tun=userspace-networking \
  --state "$STATE" \
  --socket "$SOCKET" \
  --socks5-server "127.0.0.1:10555" \
  --outbound-http-proxy-listen "127.0.0.1:10556" \
  >"$LOG" 2>&1 &

echo $! >"$PIDFILE"

for _ in $(seq 1 20); do
  status_output="$(
    tailscale --socket "$SOCKET" status 2>&1 || true
  )"

  if [ -S "$SOCKET" ] && [ -n "$status_output" ] && [[ "$status_output" != *"failed to connect"* ]]; then
    echo "tailscaled userspace daemon started"
    echo "socket: $SOCKET"
    echo "log: $LOG"
    exit 0
  fi
  sleep 0.5
done

echo "tailscaled userspace daemon did not become ready"
echo "log: $LOG"
exit 1
