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

echo "==> Installing touchscreen-ctl to /usr/local/bin"
install -m 755 "$(dirname "$0")/touchscreen-ctl" /usr/local/bin/touchscreen-ctl

echo "==> Adding passwordless sudo rule for touchscreen-ctl (user: $REAL_USER)"
printf '%s ALL=(root) NOPASSWD: /usr/local/bin/touchscreen-ctl\n' "$REAL_USER" \
  > /etc/sudoers.d/touchscreen-toggle
chmod 440 /etc/sudoers.d/touchscreen-toggle
visudo -c -f /etc/sudoers.d/touchscreen-toggle

echo "==> Installing the Omarchy bar widget"
install -d "$REAL_HOME/.config/omarchy/plugins/nicow.touchscreen/i18n"
install -m 644 "$(dirname "$0")/plugin/manifest.json" \
  "$REAL_HOME/.config/omarchy/plugins/nicow.touchscreen/manifest.json"
install -m 644 "$(dirname "$0")/plugin/BarWidget.qml" \
  "$REAL_HOME/.config/omarchy/plugins/nicow.touchscreen/BarWidget.qml"
install -m 644 "$(dirname "$0")/plugin/i18n/en.json" \
  "$REAL_HOME/.config/omarchy/plugins/nicow.touchscreen/i18n/en.json"
chown -R "$REAL_USER:$REAL_USER" "$REAL_HOME/.config/omarchy/plugins/nicow.touchscreen"

echo "==> Adding the 'touchscreen' command"
install -d -o "$REAL_USER" -g "$REAL_USER" "$REAL_HOME/.local/bin"
cat > "$REAL_HOME/.local/bin/touchscreen" <<'WRAPPER'
#!/bin/bash
# Toggle the touchscreen (ELAN2514 IRQ-storm workaround on OmniBook X Flip).
exec sudo -n /usr/local/bin/touchscreen-ctl "${1:-toggle}"
WRAPPER
chmod 755 "$REAL_HOME/.local/bin/touchscreen"
chown "$REAL_USER:$REAL_USER" "$REAL_HOME/.local/bin/touchscreen"

echo "==> Putting the widget on the bar"
sudo -u "$REAL_USER" omarchy bar put nicow.touchscreen --section right || \
  echo "    (add it later with: omarchy bar put nicow.touchscreen --section right)"

echo "Done. Touch stays on; toggle with 'touchscreen' or the bar widget."
