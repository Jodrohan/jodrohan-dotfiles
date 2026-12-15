function bt --description "CLI Bluetooth manager (bluetoothctl + fzf)"
    set -l cmd $argv[1]

    if not command -q bluetoothctl
        echo "bt: bluetoothctl not found (install bluez-utils)." >&2
        return 1
    end

    switch "$cmd"
        case c menu -h --help help
            set -l def_label (set -q bt_default_name; and test -n "$bt_default_name"; and echo "$bt_default_name"; or echo "default/paired device")
            set -l entries \
                "connect\tbt              Connect to $def_label" \
                "pick\tbt pick         Fuzzy-pick & connect to a paired device" \
                "scan\tbt scan         Scan (8s), pair, trust & connect a new device" \
                "status\tbt status       Show power state, connected devices & battery %" \
                "list\tbt list         List all paired devices" \
                "default\tbt default      Set your default Bluetooth device" \
                "down\tbt down         Disconnect connected device(s)" \
                "forget\tbt forget       Unpair/remove a saved device" \
                "on\tbt on           Power Bluetooth adapter on" \
                "off\tbt off          Power Bluetooth adapter off" \
                "fix\tbt fix          Restart bluetooth.service"

            if test "$cmd" = "help" -o "$cmd" = "-h" -o "$cmd" = "--help"; or not command -q fzf
                printf "Bluetooth Commands:\n"
                for e in $entries
                    printf "  %s\n" (printf '%b' "$e" | string split -m 1 -f 2 \t)
                end
                return 0
            end

            set -l chosen (printf '%b\n' $entries \
                | fzf --delimiter='\t' --with-nth=2 --layout=reverse --height=~55% --border=rounded \
                    --header="Bluetooth Command Menu (Enter to run, Esc to close)" --prompt="bt > ")
            test -z "$chosen"; and return 0

            set -l action (string split -m 1 -f 1 \t -- "$chosen")
            if test "$action" = "connect"
                bt
            else
                bt $action
            end
            return $status

        case status s
            set -l powered (bluetoothctl show 2>/dev/null | string match -r 'Powered: (yes|no)' | string split -f 2 ' ')
            echo "Power:   "(test -n "$powered"; and echo "$powered"; or echo "unknown")
            if set -q bt_default_name; and test -n "$bt_default_name"
                echo "Default: $bt_default_name ($bt_default_mac)"
            end

            set -l connected (bluetoothctl devices Connected 2>/dev/null)
            if test (count $connected) -eq 0
                echo "Active:  none"
                return 0
            end
            echo "Active:"
            for line in $connected
                set -l mac (string split -m 2 -f 2 ' ' -- "$line")
                set -l name (string split -m 2 -f 3 ' ' -- "$line")
                set -l batt (bluetoothctl info "$mac" 2>/dev/null | string match -r 'Battery Percentage:.*\([0-9]+\)' | string match -r '\([0-9]+\)' | string trim -c '()')
                if test -n "$batt"
                    echo "  * $name ($mac) — Battery: $batt%"
                else
                    echo "  * $name ($mac)"
                end
            end
            return 0

        case off
            bluetoothctl power off >/dev/null 2>&1
            echo "Bluetooth off."
            return 0

        case fix restart
            echo "Restarting bluetooth.service..."
            sudo systemctl restart bluetooth
            return $status
    end

    # Ensure Bluetooth is unblocked and powered on
    if command -q rfkill
        rfkill unblock bluetooth 2>/dev/null
    end
    if not bluetoothctl show 2>/dev/null | string match -q '*Powered: yes*'
        bluetoothctl power on >/dev/null 2>&1
        for i in (seq 1 10)
            bluetoothctl show 2>/dev/null | string match -q '*Powered: yes*'; and break
            sleep 0.3
        end
    end

    switch "$cmd"
        case on
            echo "Bluetooth on."
            return 0

        case list devices
            set -l active_macs (bluetoothctl devices Connected 2>/dev/null | string split -m 2 -f 2 ' ')
            set -l paired (bluetoothctl devices Paired 2>/dev/null)
            if test (count $paired) -eq 0
                echo "No paired Bluetooth devices."
                return 0
            end
            for line in $paired
                set -l mac (string split -m 2 -f 2 ' ' -- "$line")
                set -l name (string split -m 2 -f 3 ' ' -- "$line")
                set -l mark " "
                contains -- "$mac" $active_macs; and set mark "*"
                printf "%s %-28s %s\n" "$mark" "$name" "$mac"
            end
            return 0

        case down d
            set -l connected (bluetoothctl devices Connected 2>/dev/null)
            if test (count $connected) -eq 0
                echo "No Bluetooth devices connected."
                return 0
            end
            for line in $connected
                set -l mac (string split -m 2 -f 2 ' ' -- "$line")
                set -l name (string split -m 2 -f 3 ' ' -- "$line")
                bluetoothctl disconnect "$mac" >/dev/null 2>&1
                and echo "Disconnected $name ($mac)."
            end
            return 0

        case default
            set -l paired (bluetoothctl devices Paired 2>/dev/null)
            if test (count $paired) -eq 0
                echo "No paired devices found. Run 'bt scan' first." >&2
                return 1
            end
            if not command -q fzf
                echo "Install fzf to pick a default device." >&2
                return 1
            end
            set -l chosen (for line in $paired
                set -l mac (string split -m 2 -f 2 ' ' -- "$line")
                set -l name (string split -m 2 -f 3 ' ' -- "$line")
                printf "%s\t%s\t%-28s %s\n" "$mac" "$name" "$name" "$mac"
            end | fzf --delimiter='\t' --with-nth=3 --layout=reverse --height=~40% --border=rounded --prompt="Default BT > ")
            test -z "$chosen"; and return 0
            set -U bt_default_mac (string split -m 2 -f 1 \t -- "$chosen")
            set -U bt_default_name (string split -m 2 -f 2 \t -- "$chosen")
            echo "Default Bluetooth device set to: $bt_default_name ($bt_default_mac)"
            return 0

        case pick p
            set -l paired (bluetoothctl devices Paired 2>/dev/null)
            if test (count $paired) -eq 0
                echo "No paired devices. Run 'bt scan' to pair one." >&2
                return 1
            end
            if not command -q fzf
                bt list
                return 0
            end
            set -l active_macs (bluetoothctl devices Connected 2>/dev/null | string split -m 2 -f 2 ' ')
            set -l chosen (for line in $paired
                set -l mac (string split -m 2 -f 2 ' ' -- "$line")
                set -l name (string split -m 2 -f 3 ' ' -- "$line")
                set -l mark " "
                contains -- "$mac" $active_macs; and set mark "*"
                printf "%s\t%s\t%s %-26s %s\n" "$mac" "$name" "$mark" "$name" "$mac"
            end | fzf --delimiter='\t' --with-nth=3 --layout=reverse --height=~45% --border=rounded --prompt="Connect BT > ")
            test -z "$chosen"; and return 0
            set -l mac (string split -m 2 -f 1 \t -- "$chosen")
            set -l name (string split -m 2 -f 2 \t -- "$chosen")
            echo "Connecting to $name ($mac)..."
            if bluetoothctl connect "$mac" >/dev/null 2>&1
                echo "Connected to $name."
            else
                echo "bt: failed to connect to $name." >&2
                return 1
            end
            return 0

        case scan pair
            echo "Scanning for Bluetooth devices (8s)..."
            bluetoothctl --timeout 8 scan on >/dev/null 2>&1
            set -l found (bluetoothctl devices 2>/dev/null)
            if test (count $found) -eq 0
                echo "No Bluetooth devices found." >&2
                return 1
            end
            if not command -q fzf
                printf '%s\n' $found
                return 0
            end
            set -l chosen (for line in $found
                set -l mac (string split -m 2 -f 2 ' ' -- "$line")
                set -l name (string split -m 2 -f 3 ' ' -- "$line")
                printf "%s\t%s\t%-28s %s\n" "$mac" "$name" "$name" "$mac"
            end | fzf --delimiter='\t' --with-nth=3 --layout=reverse --height=~50% --border=rounded --prompt="Pair & Connect > ")
            test -z "$chosen"; and return 0
            set -l mac (string split -m 2 -f 1 \t -- "$chosen")
            set -l name (string split -m 2 -f 2 \t -- "$chosen")
            echo "Pairing & trusting $name ($mac)..."
            bluetoothctl trust "$mac" >/dev/null 2>&1
            bluetoothctl pair "$mac"
            and bluetoothctl connect "$mac"
            return $status

        case forget remove
            set -l paired (bluetoothctl devices Paired 2>/dev/null)
            if test (count $paired) -eq 0
                echo "No paired devices to forget."
                return 0
            end
            set -l mac ""
            set -l name ""
            if test (count $argv) -ge 2
                set -l query (string lower -- (string join " " -- $argv[2..-1]))
                for line in $paired
                    set -l m (string split -m 2 -f 2 ' ' -- "$line")
                    set -l n (string split -m 2 -f 3 ' ' -- "$line")
                    if test (string lower -- "$m") = "$query"; or string match -q -- "*$query*" (string lower -- "$n")
                        set mac "$m"
                        set name "$n"
                        break
                    end
                end
            else if command -q fzf
                set -l chosen (for line in $paired
                    set -l m (string split -m 2 -f 2 ' ' -- "$line")
                    set -l n (string split -m 2 -f 3 ' ' -- "$line")
                    printf "%s\t%s\t%-28s %s\n" "$m" "$n" "$n" "$m"
                end | fzf --delimiter='\t' --with-nth=3 --layout=reverse --height=~40% --border=rounded --prompt="Forget BT > ")
                test -z "$chosen"; and return 0
                set mac (string split -m 2 -f 1 \t -- "$chosen")
                set name (string split -m 2 -f 2 \t -- "$chosen")
            end
            if test -z "$mac"
                echo "bt forget: device not found." >&2
                return 1
            end
            bluetoothctl remove "$mac" >/dev/null 2>&1
            and echo "Removed $name ($mac)."
            if set -q bt_default_mac; and test "$bt_default_mac" = "$mac"
                set -e bt_default_mac bt_default_name
            end
            return $status
    end

    # Default connect (`bt`) or partial-name/MAC connect (`bt sony`)
    set -l target_mac ""
    set -l target_name ""

    if test -z "$cmd"
        if set -q bt_default_mac; and test -n "$bt_default_mac"
            set target_mac "$bt_default_mac"
            set target_name "$bt_default_name"
        else
            set -l paired (bluetoothctl devices Paired 2>/dev/null)
            if test (count $paired) -eq 1
                set target_mac (string split -m 2 -f 2 ' ' -- "$paired[1]")
                set target_name (string split -m 2 -f 3 ' ' -- "$paired[1]")
            else
                bt pick
                return $status
            end
        end
    else
        set -l query (string lower -- (string join " " -- $argv))
        for line in (bluetoothctl devices Paired 2>/dev/null)
            set -l m (string split -m 2 -f 2 ' ' -- "$line")
            set -l n (string split -m 2 -f 3 ' ' -- "$line")
            if test (string lower -- "$m") = "$query"; or string match -q -- "*$query*" (string lower -- "$n")
                set target_mac "$m"
                set target_name "$n"
                break
            end
        end
        if test -z "$target_mac"
            echo "bt: no paired device matching '$query'. Try 'bt scan' to pair a new one." >&2
            return 1
        end
    end

    if bluetoothctl info "$target_mac" 2>/dev/null | string match -q '*Connected: yes*'
        echo "Already connected to $target_name ($target_mac)."
        return 0
    end

    echo "Connecting to $target_name ($target_mac)..."
    if bluetoothctl connect "$target_mac" >/dev/null 2>&1
        set -l batt (bluetoothctl info "$target_mac" 2>/dev/null | string match -r 'Battery Percentage:.*\([0-9]+\)' | string match -r '\([0-9]+\)' | string trim -c '()')
        if test -n "$batt"
            echo "Connected to $target_name (Battery: $batt%)."
        else
            echo "Connected to $target_name."
        end
    else
        echo "bt: failed to connect to $target_name — make sure it's powered on and in range." >&2
        return 1
    end
end
