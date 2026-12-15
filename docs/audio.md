# `audio` (`a`) — CLI Audio Manager for Fish

A zero-GUI, terminal-native audio manager written as an auto-loaded Fish function for **CachyOS** running **PipeWire + WirePlumber (`wpctl`)**.

It replaces `pavucontrol` with instant percentage volume control (`a 100`, `a +10`, `a -10`), a top-anchored interactive `fzf` command palette (`a c`), fuzzy output/microphone switching, mute toggles, and one-command PipeWire recovery.

## Quick Start

Use either the short alias **`a`** or the full command **`audio`**:

```fish
a 60        # Set volume to 60% (auto-unmutes)
a +10       # Increase volume by 10%
a -10       # Decrease volume by 10%
a c         # Open the top interactive command menu (Enter to run, Esc to close)
```

Fish tab-completion is inherited automatically by `a` via `--wraps audio`—type `a ` and press `Tab` to browse all subcommands inline.

## Command Reference

| Command | Alias | Description |
| :--- | :--- | :--- |
| `a` | `a status`, `a s` | Show current output volume, mute state, active sink & mic status |
| `a <0-150>` | — | Set exact output volume percentage and unmute (capped at 150%) |
| `a +<N>` / `a -<N>` | — | Raise or lower output volume by `N%` |
| `a c` | `a menu` | Open the interactive `fzf` command palette at the top of the terminal |
| `a sink` | `a out` | Fuzzy-switch audio output (laptop speakers, Bluetooth, HDMI, etc.) |
| `a m` | `a mute` | Toggle output mute |
| `a up` / `a down` | — | Raise or lower volume by 5% |
| `a mic` | — | Toggle microphone mute |
| `a mic pick` | — | Fuzzy-switch microphone input source |
| `a fix` | `a restart` | Restart `pipewire`, `pipewire-pulse`, and `wireplumber` user services |
| `a help` | `-h`, `--help` | Print a static list of all commands |

## Files & Dependencies

### Tracked Files

- **Function:** `~/.config/fish/functions/audio.fish`
- **Shortcut wrapper (`a` → `audio`):** `~/.config/fish/conf.d/shortcuts.fish`
- **Tab-completions:** `~/.config/fish/completions/audio.fish`

### Dependencies

| Package | Required | Used For |
| :--- | :--- | :--- |
| `wireplumber` (`wpctl`) | Yes | Core PipeWire volume, mute, and sink/source switching |
| `fzf` | Recommended | Interactive `a c` command palette, `a sink`, and `a mic pick` |

## Syncing with `jodrohan-dotfiles`

Register the Fish files once with your bare repo before running `backup-os`:

```fish
dotfiles add ~/.config/fish/functions/audio.fish ~/.config/fish/completions/audio.fish ~/.config/fish/conf.d/shortcuts.fish
backup-os "Add audio (a) CLI function, completions, and docs"
```

Saving this file to `~/workspace/github/jodrohan-dotfiles/docs/audio.md` ensures step `[1/5]` of `backup-os` automatically commits and pushes it to GitHub.
