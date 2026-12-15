# `wifi` — CLI Wi-Fi Manager for Fish

A zero-GUI, terminal-native Wi-Fi manager written as an auto-loaded Fish function for **CachyOS** running **NetworkManager** with the **`iwd`** backend.

It replaces graphical network applets with one-command home Wi-Fi connection, a top-anchored interactive `fzf` command palette, fuzzy network switching, connectivity diagnostics, password/QR lookup, and post-suspend recovery.

## Quick Start

You only need to remember two commands:

```fish
wifi        # Power on Wi-Fi (if off) and connect to FBI_VAN_69
wifi c      # Open the top interactive command menu (Enter to run, Esc to close)
```

Fish tab-completion is also enabled—type `wifi ` and press `Tab` to browse all subcommands and saved Wi-Fi profiles inline.

## Command Reference

| Command | Alias | Description |
| :--- | :--- | :--- |
| `wifi` | — | Turn Wi-Fi on and connect to the default SSID (`FBI_VAN_69`), printing IPv4 |
| `wifi <SSID>` | — | Connect to a saved or new network (multi-word SSIDs work without quotes) |
| `wifi c` | `wifi menu` | Open the interactive `fzf` command palette at the top of the terminal |
| `wifi pick` | `wifi p` | Rescan and fuzzy-pick a nearby network with signal strength and security |
| `wifi status` | `wifi s` | Instant snapshot of radio state, SSID, IPv4, gateway, signal %, band & rate |
| `wifi check` | — | Verify real internet access: gateway ping, `1.1.1.1` latency, DNS & public IP |
| `wifi list` | `wifi scan` | Force a rescan and print all nearby Wi-Fi networks |
| `wifi saved` | — | List all saved Wi-Fi connection profiles and autoconnect status |
| `wifi pass [SSID]` | — | Show saved password for current (or specified) SSID + terminal QR code |
| `wifi watch` | — | Live 1-second monitor of SSID, IP, signal %, frequency & link speed |
| `wifi auto <SSID> <on\|off>` | — | Toggle autoconnect for a saved profile without deleting its password |
| `wifi hidden <SSID>` | — | Connect to a hidden Wi-Fi network (`hidden yes`) |
| `wifi forget <SSID>` | — | Permanently delete a saved Wi-Fi profile |
| `wifi portal` | — | Check for a captive portal and open the login page if detected |
| `wifi hotspot [name] [pass]` | — | Start a Wi-Fi hotspot from this laptop and display its password |
| `wifi down` | — | Disconnect from the current network while keeping the Wi-Fi radio on |
| `wifi on` / `wifi off` | — | Power the Wi-Fi radio on or off |
| `wifi fix` | `wifi restart` | Restart `iwd` and `NetworkManager` (fixes Wi-Fi glitches after sleep/suspend) |
| `wifi help` | `-h`, `--help` | Print a static list of all commands |

## Files & Dependencies

### Tracked Files

- **Function:** `~/.config/fish/functions/wifi.fish`
- **Tab-completions:** `~/.config/fish/completions/wifi.fish`

### Dependencies

| Package | Required | Used For |
| :--- | :--- | :--- |
| `networkmanager` (`nmcli`) | Yes | Core Wi-Fi control, profiles, hotspot, captive portal checks |
| `iwd` | Yes | Wi-Fi backend managed under NetworkManager |
| `fzf` | Recommended | Interactive `wifi c` command palette and `wifi pick` network switcher |
| `qrencode` | Optional | Rendering scannable ANSI QR codes in `wifi pass` |
| `curl` | Optional | Fetching public IP in `wifi check` |

Install optional tools on CachyOS / Arch:

```fish
sudo pacman -S fzf qrencode
```

## Built-In `iwd` Reliability

NetworkManager paired with the `iwd` backend has two common CLI quirks that this function handles automatically:

1. **Radio wake-up & autoconnect race:** Turning Wi-Fi on returns before `iwd` finishes powering `wlan0` and scanning. `wifi` polls interface state through `unavailable`, initial `disconnected` scan ticks, and any in-progress `connecting` state so it never collides with autoconnect or throws false `No suitable device` / `No reason given` errors.
2. **Stale scan cache retry:** If `nmcli connection up` fails on a saved profile because `iwd` hasn't refreshed nearby APs yet, `wifi` automatically forces a rescan, waits briefly, and retries once before reporting an error.

## Changing the Default Network

Edit the first line inside `~/.config/fish/functions/wifi.fish`:

```fish
set -l default_ssid "FBI_VAN_69"
```

## Syncing with `jodrohan-dotfiles`

Because `backup-os` runs `dotfiles add -u` (which only stages already-tracked files), register the Fish files once with your bare repo before running `backup-os`:

```fish
dotfiles add ~/.config/fish/functions/wifi.fish ~/.config/fish/completions/wifi.fish
backup-os "Add wifi CLI function and Fish completions"
```

Any documentation placed inside `~/workspace/github/jodrohan-dotfiles/` (such as `docs/wifi.md`) is picked up automatically by step `[1/5]` of `backup-os`.
