# `screen` (`s`) — CLI Screen & Hyprland Display Manager for Fish

A zero-GUI, terminal-native brightness and display manager written as an auto-loaded Fish function for **CachyOS** running **Hyprland (Wayland)**.

It replaces graphical display settings with instant percentage brightness control (`s 50`, `s +10`, `s -10`), a top-anchored interactive `fzf` command palette (`s c`), one-command 60 Hz ↔ 144 Hz refresh rate toggling, `hyprsunset` blue-light filtering, external monitor layout switching, and DPMS screen-off.

## Quick Start

Use either the short alias **`s`** or the full command **`screen`**:

```fish
s 50        # Set laptop brightness to 50%
s +10       # Increase brightness by 10%
s -10       # Decrease brightness by 10%
s hz        # Toggle built-in panel between 60 Hz and 144 Hz
s c         # Open the top interactive command menu (Enter to run, Esc to close)
```

Fish tab-completion is inherited automatically by `s` via `--wraps screen`—type `s ` and press `Tab` to browse all subcommands inline.

## Command Reference

| Command | Alias | Description |
| :--- | :--- | :--- |
| `s` | `s status` | Show brightness %, night light state & connected displays with Hz |
| `s <0-100>` | — | Set exact backlight brightness percentage |
| `s +<N>` / `s -<N>` | — | Raise or lower backlight brightness by `N%` |
| `s c` | `s menu` | Open the interactive `fzf` command palette at the top of the terminal |
| `s up` / `s down` | — | Raise or lower brightness by 10% |
| `s hz [60\|144]` | — | Toggle between 60 Hz and 144 Hz (or set an explicit refresh rate) |
| `s night [temp]` | `s n` | Toggle `hyprsunset` blue-light filter (default `4000K`, or pass e.g. `3500`) |
| `s mon` | `s monitor` | Fuzzy-pick external monitor layout (extend right/left, mirror, external/laptop only) |
| `s off` | — | Turn display off immediately via Hyprland DPMS (any key wakes it) |
| `s help` | `-h`, `--help` | Print a static list of all commands |

## Files & Dependencies

### Tracked Files

- **Function:** `~/.config/fish/functions/screen.fish`
- **Shortcut wrapper (`s` → `screen`):** `~/.config/fish/conf.d/shortcuts.fish`
- **Tab-completions:** `~/.config/fish/completions/screen.fish`

### Dependencies

| Package | Required | Used For |
| :--- | :--- | :--- |
| `brightnessctl` | Yes | Backlight brightness control (`s 50`, `s +10`, `s -10`) |
| `hyprland` (`hyprctl`) | Yes | Refresh rate switching, display status, monitor layouts & DPMS |
| `fzf` | Recommended | Interactive `s c` command palette and `s mon` layout picker |
| `hyprsunset` | Optional | Wayland blue-light filter (`s night`) |

Install optional tools on CachyOS / Arch:

```fish
sudo pacman -S brightnessctl hyprsunset fzf
```

## Syncing with `jodrohan-dotfiles`

Register the Fish files once with your bare repo before running `backup-os`:

```fish
dotfiles add ~/.config/fish/functions/screen.fish ~/.config/fish/completions/screen.fish ~/.config/fish/conf.d/shortcuts.fish
backup-os "Add screen (s) CLI function, completions, and docs"
```

Saving this file to `~/workspace/github/jodrohan-dotfiles/docs/screen.md` ensures step `[1/5]` of `backup-os` automatically commits and pushes it to GitHub.
