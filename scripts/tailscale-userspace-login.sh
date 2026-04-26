#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)/.tailscale-userspace"
SOCKET="$ROOT/tailscaled.sock"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

bash "$SCRIPT_DIR/tailscale-userspace-start.sh"

tailscale --socket "$SOCKET" up --hostname chronoflow-dev --timeout 20s
