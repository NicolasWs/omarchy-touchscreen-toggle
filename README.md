# Omarchy touchscreen toggle

A battery-saving toggle for laptops whose touchscreen drains power on Linux,
shipped as an [Omarchy](https://omarchy.org/) bar widget plus a small root
helper. Built for the **HP OmniBook X Flip 14/16 (Intel Lunar Lake)**, whose
ELAN2514 touchscreen floods the kernel with interrupts, but useful on any
laptop where you want to switch the touchscreen off without a reboot.

![widget states](docs/widget-states.png)

## The problem

On this machine (HP OmniBook X Flip 14-fm0xxx, Omarchy 4.6, kernel 6.x/7.x
omarchy), the ELAN2514 touchscreen (04F3:4532) fires **~40,000 spurious
interrupts per second** while completely idle, with no touch events
generated. HP's ACPI firmware misroutes the touchscreen interrupt line; the
kernel keeps servicing phantom IRQs from the i2c controller.

The consequences:

- the SoC never reaches its deep package C-states (0% pc8/pc10 in powertop),
- the battery draw sits ~5 W above what the same hardware does on Windows,
- an idle desktop burns a flat ~11 W instead of ~4–6 W.

Check whether you are affected:

```bash
grep ' i2c_designware' /proc/interrupts        # note the counter...
sleep 4; grep ' i2c_designware' /proc/interrupts   # ...and see it explode
```

This is a firmware bug, not an Omarchy bug. A kernel fix for `i2c-hid-acpi`
is being discussed upstream (see [references](#references)); a HP BIOS
update may eventually fix it too. Until then, unbinding the touchscreen
driver stops the storm instantly — and this repo makes that a one-click
toggle you can also use opportunistically to save battery.

## What's in here

| Piece | What it does |
|-------|--------------|
| `touchscreen-ctl` | Root helper: `on`, `off`, `toggle`, `status`. Unbinds/binds the touchscreen's i2c-hid driver and mirrors the state to the root-owned, world-readable `/run/touchscreen-ctl.state`. |
| `sudoers.d-touchscreen-toggle` | Narrow passwordless-sudo rule for exactly that helper, so the widget and the `touchscreen` command work without prompts. |
| `plugin/` | An [Omarchy shell](https://omarchy.org/) bar widget (`nicow.touchscreen`): a tap-hand icon, bright when touch is on, dimmed when off, click to toggle. Watches the state file, so it follows CLI toggles too. |

## Install

```bash
git clone https://github.com/NicolasWs/omarchy-touchscreen-toggle.git
cd omarchy-touchscreen-toggle
sudo ./install.sh
```

The install script:

1. installs `touchscreen-ctl` to `/usr/local/bin`,
2. adds the sudoers rule for your user,
3. copies the plugin to `~/.config/omarchy/plugins/nicow.touchscreen/`,
4. adds a `touchscreen` wrapper to `~/.local/bin`,
5. puts the widget on the bar's right section.

Touch stays **on** after installing; click the widget (or run `touchscreen off`)
whenever you want the battery back.

## Usage

```bash
touchscreen          # toggle
touchscreen on       # enable touch
touchscreen off      # disable touch (stops the IRQ storm)
touchscreen status   # on / off / missing
```

Other i2c-hid touchscreens work too, if you find the device name in
`/proc/bus/input/devices` or `ls /sys/bus/i2c/devices/`:

```bash
sudo TOUCH_DEVICE=i2c-XXXX:00 /usr/local/bin/touchscreen-ctl off
```

## Uninstall

```bash
sudo ./uninstall.sh
```

## Security notes

- The passwordless sudo rule whitelists exactly one script (`touchscreen-ctl`).
  `install.sh` writes the fragment to a root-owned staging file in `/run` and
  validates it with `visudo -c` **before** publishing it to `/etc/sudoers.d/`,
  so a failed install never leaves invalid sudo policy behind.
- `install.sh` and `uninstall.sh` perform all home-directory operations (bar
  widget, `~/.local/bin/touchscreen`, `shell.json` edit) as the invoking user,
  never as root following user-controlled paths.
- The privileged helper keeps its state in root-owned `/run` (`/run/touchscreen-ctl.state`,
  mode 644) rather than inside the user's home; it lives on tmpfs, so touch
  defaults to **on** after a reboot — matching the driver being bound again.
- Upgrades are safe: the new plugin files are staged first and swapped in with
  a rename, so a failed copy can't leave a half-updated widget. If your local
  plugin or `touchscreen` wrapper edits differ from the release, they are
  backed up (`*.bak.<timestamp>`) instead of being overwritten.

## References

- [testyfishy/hp-omnibook-flip16-touchscreen-fix](https://github.com/testyfishy/hp-omnibook-flip16-touchscreen-fix) — i2c-hid-acpi DKMS quirk for the same bug (boards 8DA0/8DA1)
- [iamwaqargulzar/hp-omnibook-x-flip-16-linux-touchscreen-pen-fix](https://github.com/iamwaqargulzar/hp-omnibook-x-flip-16-linux-touchscreen-pen-fix) — ACPI table + kernel patch analysis
- [linux-i2c mailing list thread](https://ratatoskr.run/linux-i2c/2026/05/9013594/t) — `i2c_hid_acpi: ELAN2514 touchscreen causes IRQ storm`
- [Launchpad bug #2142384](https://bugs.launchpad.net/bugs/2142384)

## License

MIT
