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
PLUGIN_DIR="$HOME/.config/omarchy/plugins/nicow.touchscreen"
STAMP=$(date +%Y%m%d%H%M%S)

# Stage the new files on the same filesystem, so the swap below is a rename
# and a failed copy can never leave a half-updated plugin behind.
mkdir -p "${PLUGIN_DIR%/*}"
STAGE=$(mktemp -d "${PLUGIN_DIR%/*}/.nicow.touchscreen.stage.XXXXXX")
mkdir -p "$STAGE/i18n"
install -m 644 "$SRC/plugin/manifest.json" "$STAGE/manifest.json"
install -m 644 "$SRC/plugin/BarWidget.qml" "$STAGE/BarWidget.qml"
install -m 644 "$SRC/plugin/i18n/en.json" "$STAGE/i18n/en.json"

cat > "$STAGE/touchscreen" <<'WRAPPER'
#!/bin/bash
# Toggle the touchscreen (ELAN2514 IRQ-storm workaround on OmniBook X Flip).
exec sudo -n /usr/local/bin/touchscreen-ctl "${1:-toggle}"
WRAPPER

# Preserve local changes instead of silently overwriting them.
if [ -f "$PLUGIN_DIR/manifest.json" ] || [ -f "$PLUGIN_DIR/BarWidget.qml" ]; then
  for f in manifest.json BarWidget.qml i18n/en.json; do
    if [ -f "$PLUGIN_DIR/$f" ] && ! cmp -s "$PLUGIN_DIR/$f" "$STAGE/$f"; then
      backup="${PLUGIN_DIR}.bak.$STAMP"
      cp -a "$PLUGIN_DIR" "$backup"
      echo "    Local plugin edits backed up to: $backup"
      break
    fi
  done
fi
if [ -f "$HOME/.local/bin/touchscreen" ] && \
   ! cmp -s "$HOME/.local/bin/touchscreen" "$STAGE/touchscreen"; then
  cp -a "$HOME/.local/bin/touchscreen" "$HOME/.local/bin/touchscreen.bak.$STAMP"
  echo "    Existing 'touchscreen' command backed up to: touchscreen.bak.$STAMP"
fi

# Swap the staged tree into place; restore the old one if the rename fails.
OLD=""
if [ -d "$PLUGIN_DIR" ]; then
  OLD="${PLUGIN_DIR}.old.$STAMP"
  mv "$PLUGIN_DIR" "$OLD"
fi
if mv "$STAGE" "$PLUGIN_DIR"; then
  [ -n "$OLD" ] && rm -rf "$OLD"
else
  rm -rf "$STAGE"
  if [ -n "$OLD" ]; then mv "$OLD" "$PLUGIN_DIR"; fi
  echo "    Plugin update failed; previous installation restored." >&2
  exit 1
fi

mkdir -p "$HOME/.local/bin"
# The wrapper was staged inside the plugin tree; move it to its final place.
mv "$PLUGIN_DIR/touchscreen" "$HOME/.local/bin/touchscreen"
chmod 755 "$HOME/.local/bin/touchscreen"

# State file location used by versions before 1.1; no longer needed.
rm -f "${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/touchscreen.state"

omarchy bar put nicow.touchscreen --section right \
  || echo "    (add it later with: omarchy bar put nicow.touchscreen --section right)"
USER_PART

echo "Done. Touch stays on; toggle with 'touchscreen' or the bar widget."
