#!/usr/bin/env bash
set -euo pipefail

PID_FILE="${HOME}/.openclaw/chronoflow-transcribe.pid"
PORT="${CHRONOFLOW_TRANSCRIBE_PORT:-18790}"

if [[ -f "$PID_FILE" ]]; then
  PID="$(cat "$PID_FILE" 2>/dev/null || true)"
  if [[ -n "${PID}" ]] && kill -0 "$PID" 2>/dev/null; then
    echo "running pid=${PID} port=${PORT}"
    curl -sS "http://127.0.0.1:${PORT}/health" || true
    exit 0
  fi
fi

if lsof -nP -iTCP:"${PORT}" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "running port=${PORT}"
  curl -sS "http://127.0.0.1:${PORT}/health" || true
  exit 0
fi

echo "stopped"
exit 1
