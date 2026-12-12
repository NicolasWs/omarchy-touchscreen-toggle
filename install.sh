#!/bin/bash
# Install the touchscreen toggle: helper, sudoers rule, Omarchy bar widget.
# Run as root: sudo ./install.sh  (or pkexec ./install.sh)
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root: sudo ./install.sh" >&2
  exit 1
fi

REAL_USER=${SUDO_USER:?SUDO_USER not set — run via sudo/pkexec from your session}
REAL_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)
SRC=$(cd "$(dirname "$0")" && pwd)

echo "==> Installing touchscreen-ctl to /usr/local/bin"
install -m 755 "$SRC/touchscreen-ctl" /usr/local/bin/touchscreen-ctl

echo "==> Adding passwordless sudo rule for touchscreen-ctl (user: $REAL_USER)"
# Stage the fragment in a root-owned directory and validate it before it can
# affect sudo policy, so a failed install never leaves invalid policy active.
STAGE=$(mktemp /run/touchscreen-sudoers.XXXXXX)
printf '%s ALL=(root) NOPASSWD: /usr/local/bin/touchscreen-ctl\n' "$REAL_USER" > "$STAGE"
chmod 600 "$STAGE"
if ! visudo -cf "$STAGE"; then
  rm -f "$STAGE"
  echo "Generated sudoers fragment failed validation; sudo policy left untouched." >&2
  exit 1
fi
install -m 440 -o root -g root "$STAGE" /etc/sudoers.d/touchscreen-toggle
rm -f "$STAGE"
visudo -c -q -f /etc/sudoers.d/touchscreen-toggle

# Everything below touches the user's home, so it runs as the session user —
# never as root following user-controlled paths.
echo "==> Installing the Omarchy bar widget and 'touchscreen' command (as $REAL_USER)"
runuser -u "$REAL_USER" -- bash -s "$SRC" <<'USER_PART'
set -euo pipefail
SRC="$1"

rm -rf "$HOME/.config/omarchy/plugins/nicow.touchscreen"
mkdir -p "$HOME/.config/omarchy/plugins/nicow.touchscreen/i18n"
install -m 644 "$SRC/plugin/manifest.json" \
  "$HOME/.config/omarchy/plugins/nicow.touchscreen/manifest.json"
install -m 644 "$SRC/plugin/BarWidget.qml" \
  "$HOME/.config/omarchy/plugins/nicow.touchscreen/BarWidget.qml"
install -m 644 "$SRC/plugin/i18n/en.json" \
  "$HOME/.config/omarchy/plugins/nicow.touchscreen/i18n/en.json"

mkdir -p "$HOME/.local/bin"
cat > "$HOME/.local/bin/touchscreen" <<'WRAPPER'
#!/bin/bash
# Toggle the touchscreen (ELAN2514 IRQ-storm workaround on OmniBook X Flip).
exec sudo -n /usr/local/bin/touchscreen-ctl "${1:-toggle}"
WRAPPER
chmod 755 "$HOME/.local/bin/touchscreen"

# State file location used by versions before 1.1; no longer needed.
rm -f "${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/touchscreen.state"

omarchy bar put nicow.touchscreen --section right \
  || echo "    (add it later with: omarchy bar put nicow.touchscreen --section right)"
USER_PART

echo "Done. Touch stays on; toggle with 'touchscreen' or the bar widget."
