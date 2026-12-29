# `phone` — Android Controller CLI (`scrcpy` + `adb`)

Fish shell function for controlling an Android device (OnePlus / Android 15) over USB or Wi-Fi, with silent terminal unlocking, virtual displays, Linux webcam (`PhoneCam`), and echo-free virtual microphone (`PhoneMic`) support.

## Requirements

* **Packages:** `scrcpy`, `android-tools`, `pipewire-pulse` (`pactl`)
* **Kernel module:** `v4l2loopback` (built into `linux-cachyos`)
* **Phone settings (OnePlus / OxygenOS):**
  * **Developer Options → USB debugging:** Enabled
  * **Developer Options → Disable permission monitoring:** Enabled (required for remote terminal unlock)
  * *(Optional for `phone dex`)* Enable **Force activities to be resizable**, **Enable freeform windows**, and **Force experimental desktop mode on secondary displays**, then reboot.

## Files & Saved State

* **Function:** `~/.config/fish/functions/phone.fish`
* **Tab Completions:** `~/.config/fish/completions/phone.fish`
* **Universal Fish Variables** (auto-initialized in `~/.config/fish/fish_variables`):
  * `PHONE_IP` — Last known Wi-Fi IP address
  * `PHONE_CAM_BACK_ORIENT` — Default rear webcam orientation (`180`)
  * `PHONE_CAM_FRONT_ORIENT` — Default front webcam orientation (`0`)
* **Logs:** `/tmp/scrcpy-$USER.log`

## Commands

| Command | Aliases | Description |
| :--- | :--- | :--- |
| `phone [flags]` | — | Auto-select USB if plugged in, otherwise Wi-Fi (forwards extra `scrcpy` flags directly) |
| `phone wired [flags]` | `u`, `usb` | Mirror over USB with screen off, UHID keyboard (`-K`), and auto-unlock |
| `phone wireless [IP]` | `w`, `wifi` | Mirror over Wi-Fi; if USB is plugged in, detects IP, enables TCP/IP `5555`, and saves `PHONE_IP` |
| `phone unlock` | — | Silently wake and unlock the phone from a hidden terminal PIN/password prompt |
| `phone desktop [flags]` | `dex` | Launch a separate resizable virtual Android display (use `-x` for live flex resizing) |
| `phone webcam [opts]` | `cam` | Stream phone camera to `/dev/video10` (`PhoneCam`), auto-loading `v4l2loopback` |
| `phone mic [raw]` | `microphone` | Expose phone mic as a zero-echo PipeWire source (`PhoneMic`) and clean up on exit |
| `phone call [opts]` | — | Stream `PhoneCam` + `PhoneMic` together in one synced session for Discord, Meet, or OBS |
| `phone audio` | — | Stream phone speaker audio to laptop speakers/headphones (no video window) |
| `phone record [file.mp4]` | `rec` | Mirror and save screen recording to `~/Videos/phone/` |
| `phone send <files...>` | `push` | Push files to `/sdcard/Download/`, or auto-install `.apk` files |
| `phone status` | `st` | Show USB/Wi-Fi state, saved IP, device model, battery %, lock state, webcam, and mic |
| `phone off` | `stop` | Close wireless port `5555`, disconnect ADB, and unload any active `PhoneMic` modules |
| `phone help` | `-h`, `--help` | Print command usage instantly without waking ADB |

## Smart Features

* **Background Detachment:** Mirror (`wired`, `wireless`) and `desktop` modes run via `nohup` + `disown`, so you can close the terminal immediately without closing the phone window.
* **Silent Terminal Unlock + USB Reset Retry:** Detects lock state via `dumpsys window`, prompts silently (`read -s` — never saved to shell history), clears sensitive variables immediately, and automatically waits/retries if OxygenOS briefly resets USB on unlock.
* **Fast Wi-Fi Checks & Cleanup:** Drops stale `offline` ADB entries automatically and performs a 2-second TCP reachability check on port `5555` instead of hanging.
* **Interactive Tab Menu:** Press `Tab` after `phone ` (or after subcommands like `phone webcam `) for descriptions, saved IP, lens/orientation options, and file completion for `send`/`record`.

## Webcam & Mic Examples

```fish
phone webcam                        # Rear 1080p@30fps headless to /dev/video10 (PhoneCam)
phone cam front preview             # Front selfie lens with local preview window
phone cam back flip180 preview save # Test orientation and save as default for back lens
phone mic                           # Phone mic routed to virtual PipeWire source (PhoneMic)
phone mic raw                       # Unprocessed microphone audio (mic-unprocessed)
phone call                          # Synced PhoneCam + PhoneMic for video calls
phone call --camera-size=1280x720   # Lower-bandwidth Wi-Fi call stream
