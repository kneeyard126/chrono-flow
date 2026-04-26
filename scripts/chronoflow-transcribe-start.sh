#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PID_FILE="${HOME}/.openclaw/chronoflow-transcribe.pid"
LOG_FILE="${HOME}/Library/Logs/chronoflow-transcribe.log"
PORT="${CHRONOFLOW_TRANSCRIBE_PORT:-18790}"

mkdir -p "$(dirname "$PID_FILE")" "$(dirname "$LOG_FILE")"

if [[ -f "$PID_FILE" ]]; then
  PID="$(cat "$PID_FILE" 2>/dev/null || true)"
  if [[ -n "${PID}" ]] && kill -0 "$PID" 2>/dev/null; then
    echo "ChronoFlow transcribe server is already running (pid ${PID})"
    exit 0
  fi
  rm -f "$PID_FILE"
fi

nohup python3 "${ROOT_DIR}/scripts/chronoflow-transcribe-server.py" --port "$PORT" >>"$LOG_FILE" 2>&1 &
echo $! >"$PID_FILE"

for _ in {1..5}; do
  if lsof -nP -iTCP:"${PORT}" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "ChronoFlow transcribe server started on port ${PORT}"
    exit 0
  fi
  sleep 1
done

echo "Failed to start ChronoFlow transcribe server. Check ${LOG_FILE}" >&2
exit 1
