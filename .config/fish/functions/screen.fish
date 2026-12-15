function screen --description "CLI Screen & Hyprland display manager"
    set -l cmd $argv[1]

    # Quick brightness set: `s 50`, `s +10`, `s -10`
    if string match -qr '^[0-9]+$' -- "$cmd"
        if not command -q brightnessctl
            echo "screen: brightnessctl not found (sudo pacman -S brightnessctl)." >&2
            return 1
        end
        brightnessctl -q set "$cmd%"
        set -l pct (math "round("(brightnessctl get)" * 100 / "(brightnessctl max)")")
        echo "Brightness: $pct%"
        return 0
    else if string match -qr '^\+[0-9]+$' -- "$cmd"
        set -l step (string sub -s 2 -- "$cmd")
        brightnessctl -q set "+$step%"
        set -l pct (math "round("(brightnessctl get)" * 100 / "(brightnessctl max)")")
        echo "Brightness: $pct%"
        return 0
    else if string match -qr '^-[0-9]+$' -- "$cmd"
        set -l step (string sub -s 2 -- "$cmd")
        brightnessctl -q set "$step%-"
        set -l pct (math "round("(brightnessctl get)" * 100 / "(brightnessctl max)")")
        echo "Brightness: $pct%"
        return 0
    end

    set -l panel (hyprctl monitors 2>/dev/null | string match -r '^Monitor (eDP-[0-9]+)' | string split -f 2 ' ' | head -n 1)
    test -z "$panel"; and set panel "eDP-1"

    switch -- "$cmd"
        case c menu -h --help help
            set -l entries \
                "status\ts              Show brightness, refresh rate & active displays" \
                "up\ts up           Brightness +10% (or use: s +10 / s 50)" \
                "down\ts down         Brightness -10% (or use: s -10 / s 30)" \
                "hz\ts hz [60|144]  Toggle or set refresh rate (60 Hz ↔ 144 Hz)" \
                "night\ts night [K]    Toggle blue-light filter (hyprsunset, default 4000K)" \
                "mon\ts mon          Fuzzy-pick external monitor layout" \
                "off\ts off          Turn screen off (DPMS; any key wakes)"

            if test "$cmd" = "help" -o "$cmd" = "-h" -o "$cmd" = "--help"; or not command -q fzf
                printf "Screen Commands (use 's' or 'screen'):\n"
                for e in $entries
                    printf "  %s\n" (printf '%b' "$e" | string split -m 1 -f 2 \t)
                end
                return 0
            end

            set -l chosen (printf '%b\n' $entries \
                | fzf --delimiter='\t' --with-nth=2 --layout=reverse --height=~45% --border=rounded \
                    --header="Screen Command Menu (Enter to run, Esc to close)" --prompt="screen > ")
            test -z "$chosen"; and return 0

            set -l action (string split -m 1 -f 1 \t -- "$chosen")
            screen $action
            return $status

        case "" status
            if command -q brightnessctl
                set -l pct (math "round("(brightnessctl get)" * 100 / "(brightnessctl max)")")
                echo "Brightness: $pct%"
            end
            set -l night_state (pgrep -x hyprsunset >/dev/null 2>&1; and echo "on"; or echo "off")
            echo "NightLight: $night_state"
            if command -q hyprctl
                echo "Displays:"
                hyprctl monitors 2>/dev/null | awk '
                    /^Monitor / { name=$2 }
                    /^[[:space:]]+[0-9]+x[0-9]+@/ {
                        gsub(/^[[:space:]]+/, "", $0)
                        printf "  * %-8s %s\n", name, $1
                    }
                '
            end
            return 0

        case up
            screen +10
            return $status

        case down
            screen -10
            return $status

        case hz
            if not command -q hyprctl
                echo "screen hz: hyprctl not found." >&2
                return 1
            end
            set -l mode_line (hyprctl monitors 2>/dev/null | awk -v p="$panel" '$1=="Monitor" && $2==p {f=1; next} f && /[0-9]+x[0-9]+@/ {print $1; exit}')
            set -l res (string split -m 1 -f 1 '@' -- "$mode_line")
            set -l cur_hz (math "round("(string split -m 1 -f 2 '@' -- "$mode_line")")")
            test -z "$res"; and set res "1920x1080"

            set -l target_hz $argv[2]
            if test -z "$target_hz"
                if test "$cur_hz" -gt 90
                    set target_hz 60
                else
                    set target_hz 144
                end
            end

            hyprctl keyword monitor "$panel,$res@$target_hz,auto,1" >/dev/null
            and echo "$panel set to $res @ "$target_hz"Hz"
            return $status

        case night n
            if not command -q hyprsunset
                echo "screen night: hyprsunset not installed (sudo pacman -S hyprsunset)." >&2
                return 1
            end
            set -l temp $argv[2]
            if pgrep -x hyprsunset >/dev/null 2>&1; and test -z "$temp"
                pkill -x hyprsunset
                echo "Night light off."
                return 0
            end
            pkill -x hyprsunset 2>/dev/null
            test -z "$temp"; and set temp 4000
            nohup hyprsunset -t "$temp" >/dev/null 2>&1 &
            disown
            echo "Night light on ($temp"K")."
            return 0

        case mon monitor
            if not command -q hyprctl; or not command -q fzf
                hyprctl monitors all 2>/dev/null
                return 0
            end
            set -l ext (hyprctl monitors all 2>/dev/null | string match -r '^Monitor [^ ]+' | string split -f 2 ' ' | string match -v "$panel" | head -n 1)
            if test -z "$ext"
                echo "No external monitor detected."
                return 0
            end
            set -l layout (printf "%s\n" \
                "extend-right|Extend right ($panel | $ext)" \
                "extend-left|Extend left ($ext | $panel)" \
                "mirror|Mirror laptop onto $ext" \
                "ext-only|External only ($ext)" \
                "laptop-only|Laptop only ($panel)" \
                | fzf --delimiter='|' --with-nth=2 --layout=reverse --height=~35% --border=rounded --prompt="Monitor ($ext) > ")
            test -z "$layout"; and return 0

            switch (string split -m 1 -f 1 '|' -- "$layout")
                case extend-right
                    hyprctl keyword monitor "$panel,preferred,auto,1" >/dev/null
                    hyprctl keyword monitor "$ext,preferred,auto-right,1" >/dev/null
                case extend-left
                    hyprctl keyword monitor "$panel,preferred,auto,1" >/dev/null
                    hyprctl keyword monitor "$ext,preferred,auto-left,1" >/dev/null
                case mirror
                    hyprctl keyword monitor "$panel,preferred,auto,1" >/dev/null
                    hyprctl keyword monitor "$ext,preferred,auto,1,mirror,$panel" >/dev/null
                case ext-only
                    hyprctl keyword monitor "$ext,preferred,auto,1" >/dev/null
                    hyprctl keyword monitor "$panel,disable" >/dev/null
                case laptop-only
                    hyprctl keyword monitor "$panel,preferred,auto,1" >/dev/null
                    hyprctl keyword monitor "$ext,disable" >/dev/null
            end
            screen status
            return 0

        case off
            hyprctl dispatch dpms off >/dev/null 2>&1
            return 0

        case '*'
            echo "screen: unknown command '$cmd'. Try 's c' or 's 50'." >&2
            return 1
    end
end
