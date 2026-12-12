#!/bin/bash
# Remove the touchscreen toggle: helper, sudoers rule, widget, command.
# Run as root: sudo ./uninstall.sh
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root: sudo ./uninstall.sh" >&2
  exit 1
fi

REAL_USER=${SUDO_USER:?SUDO_USER not set — run via sudo/pkexec from your session}
REAL_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)
SHELL_JSON="$REAL_HOME/.config/omarchy/shell.json"

echo "==> Removing the bar widget"
if command -v jq >/dev/null && [ -f "$SHELL_JSON" ]; then
  tmp=$(mktemp)
  # Drop the widget entry from every bar layout section.
  jq '.bar.layout |= with_entries(
        .value |= (if type == "array"
                   then map(select(.id != "nicow.touchscreen"))
                   else . end))' "$SHELL_JSON" > "$tmp" \
    && chown "$REAL_USER:$REAL_USER" "$tmp" && mv "$tmp" "$SHELL_JSON"
else
  echo "    jq not found: remove 'nicow.touchscreen' from the bar by hand"
  echo "    (bar right-click settings, or edit ~/.config/omarchy/shell.json)."
fi
rm -rf "$REAL_HOME/.config/omarchy/plugins/nicow.touchscreen"

echo "==> Removing the 'touchscreen' command"
rm -f "$REAL_HOME/.local/bin/touchscreen"

echo "==> Removing the sudoers rule"
rm -f /etc/sudoers.d/touchscreen-toggle

echo "==> Removing the helper"
rm -f /usr/local/bin/touchscreen-ctl

echo "Done. If touch is currently disabled, re-enable it first:"
echo "  sudo /usr/local/bin/touchscreen-ctl on   (before removing the helper)"
