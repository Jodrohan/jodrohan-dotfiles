function audio --description "CLI Audio manager (PipeWire wpctl + fzf)"
    set -l cmd $argv[1]

    if not command -q wpctl
        echo "audio: wpctl not found (install wireplumber)." >&2
        return 1
    end

    # Quick volume set: `a 100`, `a +10`, `a -10`
    if string match -qr '^[0-9]+$' -- "$cmd"
        wpctl set-mute @DEFAULT_AUDIO_SINK@ 0
        wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ "$cmd%"
        set -l raw (wpctl get-volume @DEFAULT_AUDIO_SINK@)
        set -l pct (math "round("(string match -r '[0-9.]+' -- "$raw")" * 100)")
        echo "Volume: $pct%"
        return 0
    else if string match -qr '^\+[0-9]+$' -- "$cmd"
        set -l step (string sub -s 2 -- "$cmd")
        wpctl set-mute @DEFAULT_AUDIO_SINK@ 0
        wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ "$step%+"
        set -l raw (wpctl get-volume @DEFAULT_AUDIO_SINK@)
        set -l pct (math "round("(string match -r '[0-9.]+' -- "$raw")" * 100)")
        echo "Volume: $pct%"
        return 0
    else if string match -qr '^-[0-9]+$' -- "$cmd"
        set -l step (string sub -s 2 -- "$cmd")
        wpctl set-volume @DEFAULT_AUDIO_SINK@ "$step%-"
        set -l raw (wpctl get-volume @DEFAULT_AUDIO_SINK@)
        set -l pct (math "round("(string match -r '[0-9.]+' -- "$raw")" * 100)")
        echo "Volume: $pct%"
        return 0
    end

    switch -- "$cmd"
        case c menu -h --help help
            set -l entries \
                "status\ta              Show current volume, mute & active output" \
                "sink\ta sink         Fuzzy-switch output (speakers / BT / HDMI)" \
                "mute\ta m            Toggle output mute" \
                "up\ta up           Volume +5% (or use: a +10 / a 100)" \
                "down\ta down         Volume -5% (or use: a -10 / a 40)" \
                "mic\ta mic          Toggle microphone mute" \
                "micpick\ta mic pick     Fuzzy-switch microphone input" \
                "fix\ta fix          Restart PipeWire & WirePlumber"

            if test "$cmd" = "help" -o "$cmd" = "-h" -o "$cmd" = "--help"; or not command -q fzf
                printf "Audio Commands (use 'a' or 'audio'):\n"
                for e in $entries
                    printf "  %s\n" (printf '%b' "$e" | string split -m 1 -f 2 \t)
                end
                return 0
            end

            set -l chosen (printf '%b\n' $entries \
                | fzf --delimiter='\t' --with-nth=2 --layout=reverse --height=~45% --border=rounded \
                    --header="Audio Command Menu (Enter to run, Esc to close)" --prompt="audio > ")
            test -z "$chosen"; and return 0

            set -l action (string split -m 1 -f 1 \t -- "$chosen")
            if test "$action" = "micpick"
                audio mic pick
            else
                audio $action
            end
            return $status

        case "" status s
            set -l sink_raw (wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)
            set -l sink_pct (math "round("(string match -r '[0-9.]+' -- "$sink_raw")" * 100)")
            set -l sink_mute (string match -q '*MUTED*' -- "$sink_raw"; and echo " [MUTED]"; or echo "")
            set -l sink_name (wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null | string match -r 'node\.description = "[^"]+"' | string replace -r '^.*"' '' | string replace -r '"$' '')

            set -l mic_raw (wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null)
            set -l mic_pct (math "round("(string match -r '[0-9.]+' -- "$mic_raw")" * 100)")
            set -l mic_mute (string match -q '*MUTED*' -- "$mic_raw"; and echo " [MUTED]"; or echo "")

            echo "Output: $sink_pct%$sink_mute —$sink_name"
            echo "Mic:    $mic_pct\%$mic_mute"
            return 0

        case m mute
            wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
            audio status
            return 0

        case up
            audio +5
            return $status

        case down
            audio -5
            return $status

        case sink out
            if not command -q fzf
                wpctl status
                return 0
            end
            set -l chosen (wpctl status | awk '
                /Sinks:/ { in_sinks=1; next }
                in_sinks && /├─|└─/ { exit }
                in_sinks && /[0-9]+\./ {
                    line=$0
                    active = ($0 ~ /\*/) ? "*" : " "
                    sub(/^[^0-9]*/, "", line)
                    match(line, /^[0-9]+/)
                    id = substr(line, RSTART, RLENGTH)
                    sub(/^[0-9]+\.[[:space:]]*/, "", line)
                    sub(/[[:space:]]*\[vol:.*$/, "", line)
                    printf "%s\t%s %s\n", id, active, line
                }
            ' | fzf --delimiter='\t' --with-nth=2 --layout=reverse --height=~40% --border=rounded --prompt="Audio Output > ")
            test -z "$chosen"; and return 0
            set -l id (string split -m 1 -f 1 \t -- "$chosen")
            wpctl set-default "$id"
            audio status
            return 0

        case mic
            if test "$argv[2]" = "pick"
                if not command -q fzf
                    wpctl status
                    return 0
                end
                set -l chosen (wpctl status | awk '
                    /Sources:/ { in_src=1; next }
                    in_src && /├─|└─/ { exit }
                    in_src && /[0-9]+\./ {
                        line=$0
                        active = ($0 ~ /\*/) ? "*" : " "
                        sub(/^[^0-9]*/, "", line)
                        match(line, /^[0-9]+/)
                        id = substr(line, RSTART, RLENGTH)
                        sub(/^[0-9]+\.[[:space:]]*/, "", line)
                        sub(/[[:space:]]*\[vol:.*$/, "", line)
                        printf "%s\t%s %s\n", id, active, line
                    }
                ' | fzf --delimiter='\t' --with-nth=2 --layout=reverse --height=~40% --border=rounded --prompt="Mic Input > ")
                test -z "$chosen"; and return 0
                set -l id (string split -m 1 -f 1 \t -- "$chosen")
                wpctl set-default "$id"
                audio status
                return 0
            end
            wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
            audio status
            return 0

        case fix restart
            echo "Restarting PipeWire & WirePlumber..."
            systemctl --user restart pipewire pipewire-pulse wireplumber
            return $status

        case '*'
            echo "audio: unknown command '$cmd'. Try 'a c' or 'a 80'." >&2
            return 1
    end
end
