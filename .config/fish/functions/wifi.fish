function wifi --description "CLI Wi-Fi manager (defaults to FBI_VAN_69)"
    set -l default_ssid "FBI_VAN_69"
    set -l cmd $argv[1]

    if not command -q nmcli
        echo "wifi: nmcli not found (install networkmanager)." >&2
        return 1
    end

    if test "$cmd" != "fix" -a "$cmd" != "restart" -a "$cmd" != "c" -a "$cmd" != "menu" -a "$cmd" != "help" -a "$cmd" != "-h" -a "$cmd" != "--help"
        if test (nmcli -t -f RUNNING general 2>/dev/null) != "running"
            echo "wifi: NetworkManager is not running. Try: wifi fix" >&2
            return 1
        end
    end

    set -l iface (nmcli -t -f DEVICE,TYPE device 2>/dev/null | string match '*:wifi' | string split -m 1 -f 1 : | head -n 1)
    test -z "$iface"; and set iface "wlan0"

    # Commands that don't require waking the Wi-Fi radio first
    switch "$cmd"
        case c menu -h --help help
            set -l entries \
                "connect\twifi            Connect to $default_ssid (default)" \
                "pick\twifi pick       Fuzzy-pick & connect to a nearby network" \
                "status\twifi status     Show state, SSID, signal, band & IP" \
                "check\twifi check      Test gateway, internet ping, DNS & public IP" \
                "list\twifi list       Rescan and list nearby networks" \
                "saved\twifi saved      List saved Wi-Fi profiles" \
                "pass\twifi pass       Show saved password (+ QR code if qrencode installed)" \
                "watch\twifi watch      Live signal & link speed monitor (Ctrl+C to stop)" \
                "auto\twifi auto       Toggle autoconnect on/off for a saved network" \
                "hidden\twifi hidden     Connect to a hidden SSID" \
                "forget\twifi forget     Delete a saved Wi-Fi profile" \
                "portal\twifi portal     Check/open captive portal login page" \
                "hotspot\twifi hotspot    Start a Wi-Fi hotspot from this laptop" \
                "down\twifi down       Disconnect Wi-Fi (keep radio on)" \
                "on\twifi on         Turn Wi-Fi radio on" \
                "off\twifi off        Turn Wi-Fi radio off" \
                "fix\twifi fix        Restart iwd & NetworkManager"

            if test "$cmd" = "help" -o "$cmd" = "-h" -o "$cmd" = "--help"; or not command -q fzf
                printf "Wi-Fi Commands:\n"
                for e in $entries
                    printf "  %s\n" (string split -m 1 -f 2 \t -- "$e")
                end
                return 0
            end

            set -l chosen (printf '%b\n' $entries \
                | fzf --delimiter='\t' --with-nth=2 --layout=reverse --height=~65% --border=rounded \
                    --header="Wi-Fi Command Menu (Enter to run, Esc to close)" --prompt="wifi > ")
            test -z "$chosen"; and return 0

            set -l action (string split -m 1 -f 1 \t -- "$chosen")
            switch "$action"
                case connect
                    wifi
                case forget pass
                    set -l saved_ssid (nmcli -t -f NAME,TYPE connection show 2>/dev/null \
                        | string match '*:802-11-wireless' | string split -m 1 -f 1 : \
                        | fzf --layout=reverse --height=~40% --border=rounded --prompt="$action SSID > ")
                    test -n "$saved_ssid"; and wifi $action "$saved_ssid"
                case auto
                    set -l saved_ssid (nmcli -t -f NAME,TYPE connection show 2>/dev/null \
                        | string match '*:802-11-wireless' | string split -m 1 -f 1 : \
                        | fzf --layout=reverse --height=~40% --border=rounded --prompt="autoconnect SSID > ")
                    test -z "$saved_ssid"; and return 0
                    set -l mode (printf "on\noff\n" | fzf --layout=reverse --height=~20% --border=rounded --prompt="autoconnect ($saved_ssid) > ")
                    test -n "$mode"; and wifi auto "$saved_ssid" "$mode"
                case hidden
                    read -P "Hidden SSID: " hidden_ssid
                    test -n "$hidden_ssid"; and wifi hidden "$hidden_ssid"
                case '*'
                    wifi $action
            end
            return $status

        case status s
            set -l radio (nmcli radio wifi)
            set -l state (nmcli -t -f GENERAL.STATE device show "$iface" 2>/dev/null | string split -m 1 -f 2 :)
            set -l conn (nmcli -t -f GENERAL.CONNECTION device show "$iface" 2>/dev/null | string split -m 1 -f 2 :)
            set -l ip (nmcli -t -f IP4.ADDRESS device show "$iface" 2>/dev/null | head -n 1 | string split -m 1 -f 2 :)
            set -l gw (nmcli -t -f IP4.GATEWAY device show "$iface" 2>/dev/null | head -n 1 | string split -m 1 -f 2 :)
            set -l active (nmcli -t -f IN-USE,SIGNAL,BARS,FREQ,RATE,SECURITY device wifi list ifname "$iface" --rescan no 2>/dev/null | string match '\*:*' | head -n 1)

            echo "Radio:   $radio ($iface)"
            echo "State:   $state"
            if test -n "$conn" -a "$conn" != "--"
                echo "Network: $conn"
                test -n "$ip"; and echo "IPv4:    $ip"
                test -n "$gw" -a "$gw" != "--"; and echo "Gateway: $gw"
                if test -n "$active"
                    set -l parts (string split : -- "$active")
                    echo "Signal:  $parts[2]% $parts[3] ($parts[4], $parts[5], $parts[6])"
                end
            end
            return 0

        case check
            set -l conn (nmcli -t -f GENERAL.CONNECTION device show "$iface" 2>/dev/null | string split -m 1 -f 2 :)
            set -l gw (nmcli -t -f IP4.GATEWAY device show "$iface" 2>/dev/null | head -n 1 | string split -m 1 -f 2 :)
            echo "Network:  "(test -n "$conn" -a "$conn" != "--"; and echo "$conn"; or echo "disconnected")

            if test -n "$gw" -a "$gw" != "--"
                set -l gw_ms (ping -c 1 -W 2 "$gw" 2>/dev/null | string match -r 'time=[0-9.]+ ms')
                echo "Gateway:  $gw — "(test -n "$gw_ms"; and echo "OK ($gw_ms)"; or echo "UNREACHABLE")
            end

            set -l net_ms (ping -c 1 -W 2 1.1.1.1 2>/dev/null | string match -r 'time=[0-9.]+ ms')
            echo "Internet: 1.1.1.1 — "(test -n "$net_ms"; and echo "OK ($net_ms)"; or echo "FAILED")

            if getent hosts archlinux.org >/dev/null 2>&1
                echo "DNS:      OK"
            else
                echo "DNS:      FAILED"
            end

            if command -q curl
                set -l pub_ip (curl -fsS --max-time 3 https://ifconfig.me 2>/dev/null)
                test -n "$pub_ip"; and echo "PublicIP: $pub_ip"
            end
            return 0

        case saved
            nmcli -f NAME,AUTOCONNECT,TYPE connection show | awk 'NR==1 || /wifi/'
            return 0

        case pass
            set -l target ""
            if test (count $argv) -ge 2
                set target (string join " " -- $argv[2..-1])
            else
                set target (nmcli -t -f GENERAL.CONNECTION device show "$iface" 2>/dev/null | string split -m 1 -f 2 :)
            end
            if test -z "$target" -o "$target" = "--"
                echo "wifi pass: not connected and no SSID given." >&2
                return 1
            end
            set -l psk (nmcli -s -g 802-11-wireless-security.psk connection show "$target" 2>/dev/null)
            if test -z "$psk"
                set psk (sudo nmcli -s -g 802-11-wireless-security.psk connection show "$target" 2>/dev/null)
            end
            if test -z "$psk"
                echo "wifi pass: no saved PSK found for '$target'." >&2
                return 1
            end
            echo "SSID:     $target"
            echo "Password: $psk"
            if command -q qrencode
                echo ""
                qrencode -t ANSIUTF8 "WIFI:T:WPA;S:$target;P:$psk;;"
            end
            return 0

        case watch
            echo "Watching $iface (Ctrl+C to stop)..."
            while true
                set -l conn (nmcli -t -f GENERAL.CONNECTION device show "$iface" 2>/dev/null | string split -m 1 -f 2 :)
                set -l ip (nmcli -t -f IP4.ADDRESS device show "$iface" 2>/dev/null | head -n 1 | string split -m 1 -f 2 :)
                set -l active (nmcli -t -f IN-USE,SIGNAL,BARS,FREQ,RATE device wifi list ifname "$iface" --rescan no 2>/dev/null | string match '\*:*' | head -n 1)
                printf '\033[H\033[2J'
                echo "=== Wi-Fi Watch ($iface) — Ctrl+C to exit ==="
                echo "Time:    "(date '+%H:%M:%S')
                echo "Network: $conn"
                echo "IPv4:    $ip"
                if test -n "$active"
                    set -l parts (string split : -- "$active")
                    echo "Signal:  $parts[2]% $parts[3] | $parts[4] | $parts[5]"
                end
                sleep 1
            end
            return 0

        case auto
            if test (count $argv) -lt 3
                echo "Usage: wifi auto <SSID> <on|off>" >&2
                return 1
            end
            set -l mode $argv[-1]
            set -l target (string join " " -- $argv[2..-2])
            switch "$mode"
                case on yes true
                    nmcli connection modify "$target" connection.autoconnect yes
                    and echo "Autoconnect enabled for '$target'."
                case off no false
                    nmcli connection modify "$target" connection.autoconnect no
                    and echo "Autoconnect disabled for '$target'."
                case '*'
                    echo "Usage: wifi auto <SSID> <on|off>" >&2
                    return 1
            end
            return $status

        case forget
            if test (count $argv) -lt 2
                echo "Usage: wifi forget <SSID>" >&2
                return 1
            end
            set -l target (string join " " -- $argv[2..-1])
            nmcli connection delete "$target"
            return $status

        case portal
            set -l state (nmcli networking connectivity check 2>/dev/null)
            echo "Connectivity: $state"
            if test "$state" = "portal"
                echo "Opening captive portal in browser..."
                xdg-open "http://neverssl.com" >/dev/null 2>&1 &
            else if test "$state" = "full"
                echo "Full internet access — no captive portal."
            end
            return 0

        case down
            nmcli device disconnect "$iface"
            return $status

        case off
            nmcli radio wifi off
            echo "Wi-Fi radio off."
            return 0

        case fix restart
            echo "Restarting iwd and NetworkManager..."
            sudo systemctl restart iwd NetworkManager
            return $status
    end

    # Ensure radio is on and wait cleanly through iwd wake-up / autoconnect
    set -l just_enabled 0
    if test (nmcli radio wifi) != "enabled"
        nmcli radio wifi on
        set just_enabled 1
    end

    set -l target "$default_ssid"
    if test "$cmd" = "hidden"
        if test (count $argv) -lt 2
            echo "Usage: wifi hidden <SSID>" >&2
            return 1
        end
        set target (string join " " -- $argv[2..-1])
    else if test -n "$cmd" -a "$cmd" != "on" -a "$cmd" != "list" -a "$cmd" != "scan" -a "$cmd" != "pick" -a "$cmd" != "p" -a "$cmd" != "hotspot"
        set target (string join " " -- $argv)
    end

    set -l disc_ticks 0
    for i in (seq 1 25)
        set -l line (nmcli -t -f DEVICE,STATE,CONNECTION device 2>/dev/null | string match "$iface:*")
        set -l state (string split -m 2 -f 2 : -- "$line")
        set -l active_conn (string split -m 2 -f 3 : -- "$line")

        if test -z "$state" -o "$state" = "unavailable"
            sleep 0.4
            continue
        end
        if string match -q -- 'connecting*' "$state"
            if test -z "$active_conn" -o "$active_conn" = "$target"
                sleep 0.4
                continue
            end
            break
        end
        if test "$just_enabled" -eq 1 -a "$state" = "disconnected" -a "$disc_ticks" -lt 4
            set disc_ticks (math $disc_ticks + 1)
            sleep 0.4
            continue
        end
        break
    end

    switch "$cmd"
        case on
            echo "Wi-Fi radio on."
            return 0

        case list scan
            nmcli device wifi list ifname "$iface" --rescan yes
            return $status

        case pick p
            if not command -q fzf
                echo "fzf not installed — showing list instead:"
                nmcli device wifi list ifname "$iface" --rescan yes
                return 0
            end
            nmcli device wifi rescan ifname "$iface" 2>/dev/null
            sleep 1
            set -l chosen (nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device wifi list ifname "$iface" --rescan no \
                | awk -F: '!seen[$2]++ && $2 != "" { printf "%s\t%-2s %-28s %3s%%  %s\n", $2, ($1=="*"?"*":" "), $2, $3, $4 }' \
                | fzf --delimiter='\t' --with-nth=2 --layout=reverse --height=~45% --border=rounded --prompt="Wi-Fi > ")
            test -z "$chosen"; and return 0
            set -l picked (string split -m 1 -f 1 \t -- "$chosen")
            wifi "$picked"
            return $status

        case hotspot
            set -l hs_ssid (test (count $argv) -ge 2; and echo $argv[2]; or echo (hostname)"-ap")
            if test (count $argv) -ge 3
                nmcli device wifi hotspot ifname "$iface" ssid "$hs_ssid" password "$argv[3]"
            else
                nmcli device wifi hotspot ifname "$iface" ssid "$hs_ssid"
            end
            and nmcli device wifi show-password ifname "$iface"
            return $status

        case hidden
            nmcli device wifi connect "$target" ifname "$iface" hidden yes --ask
            return $status
    end

    # Smart connect to $target (default or specified SSID)
    set -l current (nmcli -t -f GENERAL.CONNECTION device show "$iface" 2>/dev/null | string split -m 1 -f 2 :)
    if test "$current" = "$target"
        set -l ip (nmcli -t -f IP4.ADDRESS device show "$iface" 2>/dev/null | head -n 1 | string split -m 1 -f 2 :)
        echo "Connected to $target ($ip)"
        return 0
    end

    if nmcli -t -f NAME,TYPE connection show 2>/dev/null | string match -q -- "$target:802-11-wireless"
        if not nmcli connection up "$target" ifname "$iface" >/dev/null 2>&1
            nmcli device wifi rescan ifname "$iface" 2>/dev/null
            sleep 1.5
            set current (nmcli -t -f GENERAL.CONNECTION device show "$iface" 2>/dev/null | string split -m 1 -f 2 :)
            if test "$current" != "$target"
                if not nmcli connection up "$target" ifname "$iface"
                    echo "wifi: failed to connect to '$target' (out of range or rejected)." >&2
                    return 1
                end
            end
        end
    else
        nmcli device wifi rescan ifname "$iface" 2>/dev/null
        sleep 1
        if not nmcli device wifi connect "$target" ifname "$iface" --ask
            return 1
        end
    end

    set -l ip (nmcli -t -f IP4.ADDRESS device show "$iface" 2>/dev/null | head -n 1 | string split -m 1 -f 2 :)
    echo "Connected to $target ($ip)"
end
