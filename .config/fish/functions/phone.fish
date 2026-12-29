function phone --description "Smart Android controller via scrcpy & ADB"
    set -l mode $argv[1]
    set -l extra
    if test (count $argv) -ge 2
        set extra $argv[2..]
    end

    # Instant help without waking ADB
    if contains -- "$mode" help -h --help
        set_color --bold
        echo "Usage: phone [command] [args...]"
        set_color normal
        echo "  (no args)              Auto-pick USB if plugged in, otherwise Wi-Fi"
        echo "  wired | u              Mirror over USB (auto-unlocks, background)"
        echo "  wireless | w [IP]      Mirror over Wi-Fi (auto-switches if USB plugged in)"
        echo "  unlock                 Unlock the phone directly from the terminal"
        echo "  desktop | dex          Open a resizable virtual Android display"
        echo "  webcam | cam [opts]    Linux webcam (front|back, preview, mic, 180|flip|90|270, save)"
        echo "  mic [raw]              Virtual Linux mic (PhoneMic, zero echo)"
        echo "  call [opts]            PhoneCam + PhoneMic synced (front|back, preview, raw, orient, save)"
        echo "  audio                  Stream phone speaker audio to laptop (no video)"
        echo "  record [file.mp4]      Mirror and record screen to ~/Videos/phone/"
        echo "  send <files...>        Push files to Downloads, or auto-install .apk files"
        echo "  status | st            Show connection, lock state, battery, webcam & mic"
        echo "  off | stop             Close wireless port 5555, ADB, and virtual mic"
        return 0
    end

    # Verify required tools exist
    for cmd in scrcpy adb
        if not command -q $cmd
            set_color red
            echo "Error: '$cmd' is missing. Install with: sudo pacman -S scrcpy android-tools"
            set_color normal
            return 1
        end
    end

    # Allow passing scrcpy flags directly in auto-mode (e.g. `phone --no-audio`)
    if string match -q -- '-*' "$mode"
        set extra $argv
        set mode ""
    end

    # Ensure saved IP and per-camera orientation defaults exist
    if not set -q PHONE_IP; or test -z "$PHONE_IP"
        set -U PHONE_IP 10.154.57.218
    end
    if not set -q PHONE_CAM_BACK_ORIENT; or test -z "$PHONE_CAM_BACK_ORIENT"
        set -U PHONE_CAM_BACK_ORIENT 180
    end
    if not set -q PHONE_CAM_FRONT_ORIENT; or test -z "$PHONE_CAM_FRONT_ORIENT"
        set -U PHONE_CAM_FRONT_ORIENT 0
    end

    # Inspect ADB state once and drop stale offline Wi-Fi entries
    set -l adb_out (adb devices 2>/dev/null | string match -rv '^List of devices|^\* daemon|^$')
    for stale in (printf '%s\n' $adb_out | string match -rg '^([0-9.]+:[0-9]+)\s+offline$')
        adb disconnect $stale >/dev/null 2>&1
    end

    set -l usb_serial (printf '%s\n' $adb_out | string match -rg '^([^\s:.]+)\s+device$' | head -n 1)
    set -l wifi_serial (printf '%s\n' $adb_out | string match -rg '^([0-9.]+:[0-9]+|[^\s]+\._adb-tls-connect\._tcp)\s+device$' | head -n 1)
    set -l unauth_dev (printf '%s\n' $adb_out | string match -rg '^(\S+)\s+unauthorized$' | head -n 1)

    # Keep saved IP synced if already connected on port 5555
    set -l active_wifi_ip (string match -rg '^([0-9.]+):5555$' -- "$wifi_serial")
    if test -n "$active_wifi_ip"
        set -U PHONE_IP $active_wifi_ip
    end

    # Standalone management commands
    switch "$mode"
        case off stop
            if test -n "$wifi_serial"
                adb -s $wifi_serial usb >/dev/null 2>&1
            else if test -n "$usb_serial"
                adb -s $usb_serial usb >/dev/null 2>&1
            else if timeout 1 bash -c 'exec 3<>/dev/tcp/$1/5555' _ $PHONE_IP 2>/dev/null
                adb connect "$PHONE_IP:5555" >/dev/null 2>&1
                adb -s "$PHONE_IP:5555" usb >/dev/null 2>&1
            end
            adb disconnect >/dev/null 2>&1
            if command -q pactl
                for pat in 'source_name=phone_mic\b' 'sink_name=phone_mic_sink\b'
                    for mod_id in (pactl list short modules 2>/dev/null | string match -rg '^([0-9]+)\s+.*'$pat)
                        pactl unload-module $mod_id >/dev/null 2>&1
                    end
                end
            end
            set_color green
            echo "Wireless ADB closed (port 5555 disabled) and virtual audio cleaned up."
            set_color normal
            return 0

        case status st
            set_color --bold
            echo "Phone Status"
            set_color normal
            echo "  Saved IP : $PHONE_IP"

            set -l active ""
            if test -n "$usb_serial"
                echo "  USB      : Connected ($usb_serial)"
                set active $usb_serial
            else if test -n "$unauth_dev"
                set_color yellow
                echo "  USB      : Unauthorized ($unauth_dev)"
                set_color normal
            else
                echo "  USB      : Disconnected"
            end

            if test -n "$wifi_serial"
                echo "  Wi-Fi    : Connected ($wifi_serial)"
                test -z "$active"; and set active $wifi_serial
            else if timeout 1 bash -c 'exec 3<>/dev/tcp/$1/5555' _ $PHONE_IP 2>/dev/null
                echo "  Wi-Fi    : Ready ($PHONE_IP:5555)"
            else
                echo "  Wi-Fi    : Offline"
            end

            if test -n "$active"
                set -l model (adb -s $active shell getprop ro.product.model 2>/dev/null | string trim)
                set -l android (adb -s $active shell getprop ro.build.version.release 2>/dev/null | string trim)
                set -l batt (adb -s $active shell dumpsys battery 2>/dev/null | string match -rg 'level:\s*([0-9]+)' | head -n 1)
                set -l lock_state Unlocked
                if adb -s $active shell dumpsys window 2>/dev/null | string match -rq 'mDreamingLockscreen=true|mShowingLockscreen=true|isStatusBarKeyguard=true'
                    set lock_state Locked
                end
                echo "  Device   : $model (Android $android)"
                echo "  Battery  : $batt%"
                echo "  Screen   : $lock_state"
            end

            set -l cam_info "back=$PHONE_CAM_BACK_ORIENT, front=$PHONE_CAM_FRONT_ORIENT"
            if test -e /dev/video10
                if pgrep -f -- '--v4l2-sink=/dev/video10' >/dev/null 2>&1
                    echo "  Webcam   : Streaming (/dev/video10 - PhoneCam | $cam_info)"
                else
                    echo "  Webcam   : Ready (/dev/video10 - PhoneCam | $cam_info)"
                end
            else
                echo "  Webcam   : Off ($cam_info)"
            end

            if command -q pactl; and pactl list short sources 2>/dev/null | string match -rq '\bphone_mic\b'
                echo "  Mic      : Active (PhoneMic)"
            else
                echo "  Mic      : Off"
            end
            return 0
    end

    # Auto-select transport when no subcommand is given
    if test -z "$mode"
        if test -n "$usb_serial"
            set mode wired
        else if test -n "$wifi_serial"
            set mode wireless
        else if test -n "$unauth_dev"
            set_color yellow
            echo "Phone ($unauth_dev) is unauthorized. Unlock it and tap 'Allow USB debugging'."
            set_color normal
            return 1
        else
            set mode wireless
        end
    end

    # Resolve target serial for all active commands
    set -l target ""
    set -l transport ""

    switch "$mode"
        case wired usb u
            if test -z "$usb_serial"
                if test -n "$unauth_dev"
                    set_color yellow
                    echo "Phone ($unauth_dev) is unauthorized. Unlock it and tap 'Allow USB debugging'."
                else
                    set_color red
                    echo "No USB phone detected. Check your cable and USB Debugging."
                end
                set_color normal
                return 1
            end
            set target $usb_serial
            set transport usb

        case wireless wifi w
            set -l manual_ip false
            if test (count $extra) -ge 1; and string match -rq '^[0-9]{1,3}(\.[0-9]{1,3}){3}$' -- $extra[1]
                set -U PHONE_IP $extra[1]
                set manual_ip true
                if test (count $extra) -ge 2
                    set extra $extra[2..]
                else
                    set extra
                end
            end

            if test "$manual_ip" = false; and test -n "$usb_serial"
                set -l detected_ip (adb -s $usb_serial shell ip route 2>/dev/null | string match -rg '(?:wlan|swlan|ap)\S*.*src ([0-9.]+)' | head -n 1)
                if test -z "$detected_ip"
                    set_color red
                    echo "No Wi-Fi IP found on phone. Enable Wi-Fi or Hotspot and retry."
                    set_color normal
                    return 1
                end
                set -U PHONE_IP $detected_ip
                adb disconnect >/dev/null 2>&1
                adb -s $usb_serial tcpip 5555 >/dev/null 2>&1

                set -l ready false
                for i in (seq 1 10)
                    if timeout 1 bash -c 'exec 3<>/dev/tcp/$1/5555' _ $PHONE_IP 2>/dev/null
                        set ready true
                        break
                    end
                    sleep 0.5
                end
                if test "$ready" = false
                    set_color red
                    echo "Switched to TCP/IP, but $PHONE_IP:5555 is unreachable. Check that both devices share the same network."
                    set_color normal
                    return 1
                end
                set -l conn_out (adb connect "$PHONE_IP:5555" 2>&1)
                if not string match -rq '^(already )?connected to ' -- "$conn_out"
                    set_color red
                    echo "ADB connect failed: $conn_out"
                    set_color normal
                    return 1
                end
                set target "$PHONE_IP:5555"
                set_color green
                echo "Switched to Wi-Fi ($target) — you can unplug USB now."
                set_color normal

            else if test "$manual_ip" = false; and test -n "$wifi_serial"
                set target $wifi_serial

            else
                if not timeout 2 bash -c 'exec 3<>/dev/tcp/$1/5555' _ $PHONE_IP 2>/dev/null
                    set_color red
                    echo "Phone unreachable at $PHONE_IP:5555."
                    set_color yellow
                    echo "IP changed or phone rebooted — plug in USB once and run: phone wireless"
                    set_color normal
                    return 1
                end
                set -l conn_out (adb connect "$PHONE_IP:5555" 2>&1)
                if not string match -rq '^(already )?connected to ' -- "$conn_out"
                    set_color red
                    echo "ADB connect failed: $conn_out"
                    set_color normal
                    return 1
                end
                set target "$PHONE_IP:5555"
            end
            set transport wifi

        case unlock desktop dex webcam cam mic microphone call audio record rec send push
            if test -n "$usb_serial"
                set target $usb_serial
                set transport usb
            else if test -n "$wifi_serial"
                set target $wifi_serial
                set transport wifi
            else if timeout 2 bash -c 'exec 3<>/dev/tcp/$1/5555' _ $PHONE_IP 2>/dev/null
                set -l conn_out (adb connect "$PHONE_IP:5555" 2>&1)
                if string match -rq '^(already )?connected to ' -- "$conn_out"
                    set target "$PHONE_IP:5555"
                    set transport wifi
                end
            end

            if test -z "$target"
                set_color red
                echo "No phone connected over USB, and $PHONE_IP:5555 is unreachable."
                set_color yellow
                echo "Plug in USB once and run 'phone wireless' to refresh Wi-Fi mode."
                set_color normal
                return 1
            end

        case '*'
            set_color red
            echo "Unknown command: '$mode'"
            set_color normal
            phone help
            return 1
    end

    # Check lock state and offer silent terminal unlock before interactive mirror sessions
    set -l is_locked false
    set -l just_unlocked false
    if contains -- "$mode" unlock wired usb u wireless wifi w desktop dex
        if adb -s $target shell dumpsys window 2>/dev/null | string match -rq 'mDreamingLockscreen=true|mShowingLockscreen=true|isStatusBarKeyguard=true'
            set is_locked true
        end

        if test "$mode" = unlock; and test "$is_locked" = false
            set_color green
            echo "Phone is already unlocked."
            set_color normal
            return 0
        end

        if test "$is_locked" = true
            set -l pin ""
            if not read -s -P "Phone is locked — enter PIN/Password (Enter to skip): " pin
                echo ""
                return 1
            end

            if test -n "$pin"
                set -l wake_err (adb -s $target shell input keyevent 224 2>&1)
                if string match -qi '*INJECT_EVENTS*' -- "$wake_err"
                    set -e pin
                    set_color red
                    echo "OnePlus blocked remote input. Enable 'Disable permission monitoring' in Developer Options."
                    set_color normal
                    return 1
                end

                # Compute centered swipe coordinates from actual screen size
                set -l sz (adb -s $target shell wm size 2>/dev/null | string match -rg '(\d+x\d+)' | tail -n 1)
                set -l sx 500
                set -l sy1 1600
                set -l sy2 400
                if test -n "$sz"
                    set -l dims (string split x -- $sz)
                    set sx (math "round($dims[1] / 2)")
                    set sy1 (math "round($dims[2] * 0.80)")
                    set sy2 (math "round($dims[2] * 0.25)")
                end

                sleep 0.4
                adb -s $target shell input swipe $sx $sy1 $sx $sy2 250 >/dev/null 2>&1
                sleep 0.5
                set -l safe_pin (string replace -a "'" "'\\''" -- "$pin" | string replace -a ' ' '%s')
                adb -s $target shell "input text '$safe_pin'" >/dev/null 2>&1
                adb -s $target shell input keyevent 66 >/dev/null 2>&1
                set -e pin safe_pin
                sleep 0.8

                if adb -s $target shell dumpsys window 2>/dev/null | string match -rq 'mDreamingLockscreen=true|mShowingLockscreen=true|isStatusBarKeyguard=true'
                    set_color yellow
                    echo "Still locked (wrong PIN, pattern lock, or keypad ignored text)."
                    set_color normal
                else
                    set is_locked false
                    set just_unlocked true
                    set_color green
                    echo "Unlocked!"
                    set_color normal
                end
            end

            if test "$mode" = unlock
                test "$is_locked" = false
                return $status
            end
        end
    end

    # Wait for USB/ADB to settle after unlocking (OxygenOS briefly drops USB on unlock)
    if test "$just_unlocked" = true
        sleep 1.5
        if string match -rq '^[0-9.]+:[0-9]+$' -- "$target"
            set -l target_re '^'(string escape --style=regex -- "$target")'\s+device$'
            if not adb devices 2>/dev/null | string match -rq -- "$target_re"
                adb disconnect $target >/dev/null 2>&1
                adb connect $target >/dev/null 2>&1
            end
        end
        timeout 6 adb -s $target wait-for-device >/dev/null 2>&1
    end

    # Execute the requested action
    switch "$mode"
        case wired usb u wireless wifi w desktop dex
            set -l scrcpy_flags -K
            if contains -- "$mode" desktop dex
                set -a scrcpy_flags --new-display
                set_color cyan
                echo "Launching resizable virtual display on $target..."
                set_color normal
            else
                set -a scrcpy_flags --power-off-on-close
                if test "$is_locked" = false
                    set -a scrcpy_flags -S
                else
                    set_color yellow
                    echo "Launching with display on so you can unlock (press Alt+O afterward to turn screen off)."
                    set_color normal
                end
                if test "$transport" = usb
                    set -a scrcpy_flags --stay-awake
                else
                    set -a scrcpy_flags --screen-off-timeout=600
                end
                set_color cyan
                echo "Mirroring $target ($transport)..."
                set_color normal
            end

            set -l log_file "/tmp/scrcpy-$USER.log"
            nohup scrcpy -s $target $scrcpy_flags $extra >"$log_file" 2>&1 </dev/null &
            set -l spid $last_pid
            sleep 1.5

            set -l pstat (ps -o stat= -p $spid 2>/dev/null | string trim)
            set -l alive false
            if test -n "$pstat"; and not string match -q 'Z*' -- "$pstat"
                set alive true
            else
                wait $spid 2>/dev/null
            end

            # Retry once if ADB reset mid-handshake right after unlocking
            if test "$alive" = false; and test "$just_unlocked" = true
                set_color yellow
                echo "ADB reset after unlock — waiting for device and retrying..."
                set_color normal
                sleep 1.5
                if string match -rq '^[0-9.]+:[0-9]+$' -- "$target"
                    adb disconnect $target >/dev/null 2>&1
                    adb connect $target >/dev/null 2>&1
                end
                if timeout 6 adb -s $target wait-for-device >/dev/null 2>&1
                    nohup scrcpy -s $target $scrcpy_flags $extra >"$log_file" 2>&1 </dev/null &
                    set spid $last_pid
                    sleep 1.5
                    set pstat (ps -o stat= -p $spid 2>/dev/null | string trim)
                    if test -n "$pstat"; and not string match -q 'Z*' -- "$pstat"
                        set alive true
                    else
                        wait $spid 2>/dev/null
                    end
                else
                    set_color red
                    echo "Device $target did not come back online. Check your cable or run: phone wireless"
                    set_color normal
                    return 1
                end
            end

            if test "$alive" = true
                disown $spid 2>/dev/null
                set_color green
                echo "Running in background (safe to close this terminal)."
                set_color normal
            else
                set_color red
                echo "scrcpy failed to start. Last log lines:"
                set_color normal
                tail -n 10 "$log_file"
                return 1
            end

        case webcam cam mic microphone call
            set -l use_cam false
            set -l use_mic false
            if contains -- "$mode" webcam cam call
                set use_cam true
            end
            if contains -- "$mode" mic microphone call
                set use_mic true
            end

            set -l facing back
            set -l preview false
            set -l mic_src mic
            set -l custom_orient ""
            set -l save_orient false
            set -l scrcpy_extra

            for arg in $extra
                switch "$arg"
                    case front back
                        if test "$use_cam" = true
                            set facing $arg
                        else
                            set_color red
                            echo "Option '$arg' only applies to webcam/call modes."
                            set_color normal
                            return 1
                        end
                    case preview
                        if test "$use_cam" = true
                            set preview true
                        else
                            set_color red
                            echo "Option 'preview' only applies to webcam/call modes."
                            set_color normal
                            return 1
                        end
                    case normal
                        if test "$use_cam" = true
                            set custom_orient 0
                        else
                            set_color red
                            echo "Option 'normal' only applies to webcam/call modes."
                            set_color normal
                            return 1
                        end
                    case flip
                        if test "$use_cam" = true
                            set custom_orient flip0
                        else
                            set_color red
                            echo "Option 'flip' only applies to webcam/call modes."
                            set_color normal
                            return 1
                        end
                    case 0 90 180 270 flip0 flip90 flip180 flip270
                        if test "$use_cam" = true
                            set custom_orient $arg
                        else
                            set_color red
                            echo "Option '$arg' only applies to webcam/call modes."
                            set_color normal
                            return 1
                        end
                    case save
                        if test "$use_cam" = true
                            set save_orient true
                        else
                            set_color red
                            echo "Option 'save' only applies to webcam/call modes."
                            set_color normal
                            return 1
                        end
                    case mic
                        set use_mic true
                    case raw
                        set mic_src mic-unprocessed
                        set use_mic true
                    case '-*'
                        set -a scrcpy_extra $arg
                    case '*'
                        set_color red
                        echo "Unknown option for '$mode': '$arg'"
                        set_color normal
                        return 1
                end
            end

            set -l av_flags
            set -l v4l2_dev /dev/video10
            set -l orient 0

            if test "$use_cam" = true
                set orient $PHONE_CAM_BACK_ORIENT
                if test "$facing" = front
                    set orient $PHONE_CAM_FRONT_ORIENT
                end
                if test -n "$custom_orient"
                    set orient $custom_orient
                    if test "$save_orient" = true
                        if test "$facing" = front
                            set -U PHONE_CAM_FRONT_ORIENT $orient
                        else
                            set -U PHONE_CAM_BACK_ORIENT $orient
                        end
                        set_color green
                        echo "Saved default $facing camera orientation: $orient"
                        set_color normal
                    end
                end

                set -l custom_sink (string match -rg '^--v4l2-sink=(.+)$' -- $scrcpy_extra | tail -n 1)
                if test -n "$custom_sink"
                    set v4l2_dev $custom_sink
                end

                if not test -e "$v4l2_dev"
                    if test "$v4l2_dev" = /dev/video10
                        set_color yellow
                        echo "Loading v4l2loopback (/dev/video10 - PhoneCam)..."
                        set_color normal
                        sudo modprobe v4l2loopback devices=1 video_nr=10 card_label="PhoneCam" exclusive_caps=1
                    end
                    if not test -e "$v4l2_dev"
                        set_color red
                        echo "Virtual webcam device $v4l2_dev is unavailable."
                        set_color normal
                        return 1
                    end
                end

                if pgrep -f -- "--v4l2-sink=$v4l2_dev" >/dev/null 2>&1
                    set_color yellow
                    echo "A webcam stream is already using $v4l2_dev. Stop it first."
                    set_color normal
                    return 1
                end

                set -a av_flags --video-source=camera --camera-facing=$facing
                if test "$orient" != 0; and not string match -rq '^--capture-orientation(=|$)' -- $scrcpy_extra
                    set -a av_flags --capture-orientation=$orient
                end
                if not string match -rq '^--v4l2-sink(=|$)' -- $scrcpy_extra
                    set -a av_flags --v4l2-sink=$v4l2_dev
                end
                if not string match -rq '^--camera-size(=|$)' -- $scrcpy_extra
                    set -a av_flags --camera-size=1920x1080
                end
                if not string match -rq '^--camera-fps(=|$)' -- $scrcpy_extra
                    set -a av_flags --camera-fps=30
                end
                if test "$preview" = false
                    set -a av_flags --no-video-playback
                end
            else
                set -a av_flags --no-video
            end

            set -l sink_mod ""
            set -l src_mod ""
            if test "$use_mic" = true
                if not command -q pactl
                    set_color red
                    echo "Error: 'pactl' is missing. Install with: sudo pacman -S pipewire-pulse"
                    set_color normal
                    return 1
                end

                # Remove any stale virtual mic modules before creating fresh ones
                for pat in 'source_name=phone_mic\b' 'sink_name=phone_mic_sink\b'
                    for mod_id in (pactl list short modules 2>/dev/null | string match -rg '^([0-9]+)\s+.*'$pat)
                        pactl unload-module $mod_id >/dev/null 2>&1
                    end
                end

                set sink_mod (pactl load-module module-null-sink sink_name=phone_mic_sink sink_properties=device.description=PhoneMic_Sink 2>/dev/null)
                set src_mod (pactl load-module module-remap-source master=phone_mic_sink.monitor source_name=phone_mic source_properties=device.description=PhoneMic 2>/dev/null)

                if test -z "$sink_mod"; or test -z "$src_mod"
                    test -n "$src_mod"; and pactl unload-module $src_mod >/dev/null 2>&1
                    test -n "$sink_mod"; and pactl unload-module $sink_mod >/dev/null 2>&1
                    set_color red
                    echo "Failed to create PipeWire virtual mic. Check that pipewire-pulse is running."
                    set_color normal
                    return 1
                end

                set -a av_flags --audio-source=$mic_src
            else
                set -a av_flags --no-audio
            end

            set_color cyan
            if test "$use_cam" = true; and test "$use_mic" = true
                echo "Streaming PhoneCam ($v4l2_dev, $facing, orient=$orient) + PhoneMic ($mic_src) from $target..."
            else if test "$use_cam" = true
                echo "Streaming PhoneCam ($v4l2_dev, $facing, orient=$orient) from $target..."
            else
                echo "Streaming PhoneMic ($mic_src) from $target..."
            end
            set_color green
            echo "Select PhoneCam / PhoneMic in Discord, Meet, or OBS. Press Ctrl+C to stop."
            set_color normal

            if test "$use_mic" = true
                env SDL_AUDIODRIVER=pulseaudio PULSE_SINK=phone_mic_sink scrcpy -s $target $av_flags $scrcpy_extra
                pactl unload-module $src_mod >/dev/null 2>&1
                pactl unload-module $sink_mod >/dev/null 2>&1
                set_color yellow
                echo "Virtual mic (PhoneMic) stopped and removed."
                set_color normal
            else
                scrcpy -s $target $av_flags $scrcpy_extra
            end

        case audio
            set_color cyan
            echo "Streaming audio from $target (Ctrl+C to stop)..."
            set_color normal
            scrcpy -s $target --no-video $extra

        case record rec
            set -l out_dir ~/Videos/phone
            set -l out_file "$out_dir/phone_"(date +%Y%m%d_%H%M%S)".mp4"
            if test (count $extra) -ge 1; and not string match -q -- '-*' "$extra[1]"
                set out_file $extra[1]
                if test (count $extra) -ge 2
                    set extra $extra[2..]
                else
                    set extra
                end
            end
            mkdir -p (path dirname -- "$out_file")
            set_color green
            echo "Recording $target -> $out_file (close window or Ctrl+C to save)..."
            set_color normal
            scrcpy -s $target -K --record="$out_file" $extra

        case send push
            if test (count $extra) -eq 0
                echo "Usage: phone send <file1> [file2 ...]"
                echo "  .apk files install automatically; other files go to /sdcard/Download/"
                return 1
            end
            for f in $extra
                if not test -e "$f"
                    set_color red
                    echo "Skipping missing file: $f"
                    set_color normal
                    continue
                end
                if string match -rqi '\.apk$' -- "$f"
                    set_color cyan
                    echo "Installing APK -> $f"
                    set_color normal
                    adb -s $target install -r "$f"
                else
                    set_color cyan
                    echo "Pushing to Downloads -> $f"
                    set_color normal
                    adb -s $target push "$f" /sdcard/Download/
                end
            end
    end
end
