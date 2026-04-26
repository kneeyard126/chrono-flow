#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
LAUNCH_LABEL="app.chronoflow.transcribe"
PLIST_PATH="${HOME}/Library/LaunchAgents/${LAUNCH_LABEL}.plist"
LOG_DIR="${HOME}/Library/Logs"
mkdir -p "$(dirname "$PLIST_PATH")" "$LOG_DIR"

cat >"$PLIST_PATH" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${LAUNCH_LABEL}</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/bin/python3</string>
    <string>${ROOT_DIR}/scripts/chronoflow-transcribe-server.py</string>
    <string>--port</string>
    <string>18790</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>WorkingDirectory</key>
  <string>${ROOT_DIR}</string>
  <key>StandardOutPath</key>
  <string>${LOG_DIR}/chronoflow-transcribe.log</string>
  <key>StandardErrorPath</key>
  <string>${LOG_DIR}/chronoflow-transcribe.log</string>
</dict>
</plist>
PLIST

launchctl bootout "gui/$(id -u)" "$PLIST_PATH" >/dev/null 2>&1 || true
launchctl bootstrap "gui/$(id -u)" "$PLIST_PATH"
launchctl kickstart -k "gui/$(id -u)/${LAUNCH_LABEL}"

echo "Installed launch agent at ${PLIST_PATH}"
