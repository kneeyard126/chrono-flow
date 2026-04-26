#!/usr/bin/env bash
set -euo pipefail

ARG1="${1:-}"
ARG2="${2:-}"
AGENT_ID="chronoflow"
BASE_URL="http://127.0.0.1:18789"

if [[ "$ARG1" =~ ^https?:// ]]; then
  BASE_URL="$ARG1"
  AGENT_ID="${ARG2:-chronoflow}"
else
  AGENT_ID="${ARG1:-chronoflow}"
  BASE_URL="${ARG2:-http://127.0.0.1:18789}"
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 not found"
  exit 1
fi

TOKEN="$(python3 - <<'PY'
import json
from pathlib import Path
cfg = json.loads(Path.home().joinpath(".openclaw/openclaw.json").read_text())
print(cfg["gateway"]["auth"]["token"])
PY
)"

ENDPOINT="${BASE_URL%/}/v1/responses"
if [ "${BASE_URL%/}" != "${BASE_URL%/v1/responses}" ]; then
  ENDPOINT="${BASE_URL%/}"
fi

curl -sS -X POST "$ENDPOINT" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d @- <<JSON
{
  "model": "openclaw:${AGENT_ID}",
  "instructions": "You are testing Chrono Flow connectivity. Return one JSON object only.",
  "input": "Return this exact JSON: {\"ok\":true,\"agent\":\"${AGENT_ID}\"}",
  "max_output_tokens": 120
}
JSON
