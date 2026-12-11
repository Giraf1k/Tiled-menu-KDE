#!/usr/bin/env bash
set -euo pipefail

APPLET_ID="com.local.kickoff.folders"

if ! command -v kpackagetool6 >/dev/null 2>&1; then
    echo "Error: kpackagetool6 not found." >&2
    exit 1
fi

if kpackagetool6 --type=Plasma/Applet --show "${APPLET_ID}" >/dev/null 2>&1; then
    echo "Removing ${APPLET_ID}..."
    kpackagetool6 --type=Plasma/Applet --remove "${APPLET_ID}"
    echo "Removed successfully."
    echo "Tip: Switch back to the standard 'Application Launcher' via 'Show Alternatives...', then run:"
    echo "  systemctl --user restart plasma-plasmashell"
else
    echo "${APPLET_ID} is not installed."
fi
