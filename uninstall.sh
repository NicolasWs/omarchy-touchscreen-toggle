#!/bin/bash
# Remove the touchscreen toggle: helper, sudoers rule, widget, command.
# Run as root: sudo ./uninstall.sh
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root: sudo ./uninstall.sh" >&2
  exit 1
fi

REAL_USER=${SUDO_USER:?SUDO_USER not set — run via sudo/pkexec from your session}

echo "==> Removing the helper's state file"
rm -f /run/touchscreen-ctl.state

# Home-directory cleanup runs as the session user, not as root.
echo "==> Removing the bar widget and 'touchscreen' command (as $REAL_USER)"
runuser -u "$REAL_USER" -- bash -s <<'USER_PART'
SHELL_JSON="$HOME/.config/omarchy/shell.json"
if command -v jq >/dev/null && [ -f "$SHELL_JSON" ]; then
  tmp=$(mktemp)
  # Drop the widget entry from every bar layout section.
  jq '.bar.layout |= with_entries(
        .value |= (if type == "array"
                   then map(select(.id != "nicow.touchscreen"))
                   else . end))' "$SHELL_JSON" > "$tmp" \
    && mv "$tmp" "$SHELL_JSON"
else
  echo "    jq not found: remove 'nicow.touchscreen' from the bar by hand"
  echo "    (bar right-click settings, or edit ~/.config/omarchy/shell.json)."
fi
rm -rf "$HOME/.config/omarchy/plugins/nicow.touchscreen" \
       "$HOME/.config/omarchy/plugins/"nicow.touchscreen.bak.* \
       "$HOME/.config/omarchy/plugins/"nicow.touchscreen.old.* 2>/dev/null || true
rm -f "$HOME/.local/bin/touchscreen" "$HOME/.local/bin/"touchscreen.bak.* 2>/dev/null || true
# State file location used by versions before 1.1.
rm -f "${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/touchscreen.state"
USER_PART

echo "==> Removing the sudoers rule"
rm -f /etc/sudoers.d/touchscreen-toggle

echo "==> Removing the helper"
rm -f /usr/local/bin/touchscreen-ctl

echo "Done. If touch is currently disabled, re-enable it first:"
echo "  sudo /usr/local/bin/touchscreen-ctl on   (before removing the helper)"
