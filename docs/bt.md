# `bt` — CLI Bluetooth Manager for Fish

A zero-GUI, terminal-native Bluetooth manager written as an auto-loaded Fish function for **CachyOS** running **BlueZ (`bluetoothctl`)**.

It pairs with [`wifi.md`](wifi.md) to replace graphical tray applets with one-command default device connection, a top-anchored interactive `fzf` command palette, partial-name matching, battery reporting, 8-second scan-and-pair, and post-suspend recovery.

## Quick Start

You only need to remember two commands (plus a one-time setup):

```fish
bt default  # One-time: pick your main earbuds/headphones/speaker
bt          # Power on Bluetooth (if off) and connect to your default device
bt c        # Open the top interactive command menu (Enter to run, Esc to close)
```

Fish tab-completion is also enabled—type `bt ` and press `Tab` to browse all subcommands and paired device names inline.

## Command Reference

| Command | Alias | Description |
| :--- | :--- | :--- |
| `bt` | — | Power on Bluetooth and connect to your default device (or fuzzy-pick if unset) |
| `bt <name\|MAC>` | — | Connect to a paired device by partial case-insensitive name (e.g. `bt buds`) or MAC |
| `bt c` | `bt menu` | Open the interactive `fzf` command palette at the top of the terminal |
| `bt pick` | `bt p` | Fuzzy-pick a paired device to connect (`*` marks active devices) |
| `bt scan` | `bt pair` | Scan for nearby devices (8s), fuzzy-pick one, trust, pair & connect |
| `bt status` | `bt s` | Show adapter power state, default device, active connections & battery % |
| `bt list` | `bt devices` | List all paired devices with MAC addresses and active markers |
| `bt default` | — | Pick and save your default Bluetooth device (persisted across sessions) |
| `bt down` | `bt d` | Disconnect all currently connected Bluetooth devices |
| `bt forget [name]` | `bt remove` | Unpair and remove a saved device (opens `fzf` if no name is given) |
| `bt on` / `bt off` | — | Power the Bluetooth adapter on or off |
| `bt fix` | `bt restart` | Restart `bluetooth.service` (fixes Bluetooth glitches after sleep/suspend) |
| `bt help` | `-h`, `--help` | Print a static list of all commands |

## Files & Dependencies

### Tracked Files

- **Function:** `~/.config/fish/functions/bt.fish`
- **Tab-completions:** `~/.config/fish/completions/bt.fish`

### Dependencies

| Package | Required | Used For |
| :--- | :--- | :--- |
| `bluez` & `bluez-utils` (`bluetoothctl`) | Yes | Core Bluetooth adapter control, scanning, pairing, battery info |
| `fzf` | Recommended | Interactive `bt c` command palette, `bt pick`, `bt scan`, `bt default`, `bt forget` |
| `util-linux` (`rfkill`) | Optional | Automatically unblocking soft-blocked Bluetooth before powering on |

Install on CachyOS / Arch if missing:

```fish
sudo pacman -S bluez bluez-utils fzf
```

## Built-In Reliability

1. **Soft-block & power-on wait:** Before connecting or scanning, `bt` runs `rfkill unblock bluetooth` (if available), powers the adapter on, and polls `bluetoothctl show` until `Powered: yes` so connection calls never race ahead of the adapter waking up.
2. **No hardcoded MAC addresses:** Your default device is stored in Fish universal variables (`$bt_default_mac` and `$bt_default_name`), so you can switch defaults anytime with `bt default` without editing `bt.fish`. If you unpair your default device via `bt forget`, those variables are automatically cleared.
3. **Partial-name matching:** You never need to memorize MAC addresses—running `bt sony` or `bt buds` matches any paired device case-insensitively and connects.

## Syncing with `jodrohan-dotfiles`

Register the new Fish files once with your bare repo before running `backup-os`:

```fish
dotfiles add ~/.config/fish/functions/bt.fish ~/.config/fish/completions/bt.fish
backup-os "Add bt CLI function, completions, and docs"
```

Saving this file to `~/workspace/github/jodrohan-dotfiles/docs/bt.md` ensures step `[1/5]` of `backup-os` automatically commits and pushes it to GitHub.
