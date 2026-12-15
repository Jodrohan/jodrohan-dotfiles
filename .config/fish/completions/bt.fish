complete -c bt -f
complete -c bt -n "__fish_use_subcommand" -a "c" -d "Open interactive command menu"
complete -c bt -n "__fish_use_subcommand" -a "pick" -d "Fuzzy-pick a paired device"
complete -c bt -n "__fish_use_subcommand" -a "scan" -d "Scan, pair & connect a new device"
complete -c bt -n "__fish_use_subcommand" -a "status" -d "Show power, active devices & battery"
complete -c bt -n "__fish_use_subcommand" -a "list" -d "List paired devices"
complete -c bt -n "__fish_use_subcommand" -a "default" -d "Set default Bluetooth device"
complete -c bt -n "__fish_use_subcommand" -a "down" -d "Disconnect connected devices"
complete -c bt -n "__fish_use_subcommand" -a "forget" -d "Unpair/remove a device"
complete -c bt -n "__fish_use_subcommand" -a "on" -d "Power Bluetooth on"
complete -c bt -n "__fish_use_subcommand" -a "off" -d "Power Bluetooth off"
complete -c bt -n "__fish_use_subcommand" -a "fix" -d "Restart bluetooth.service"
complete -c bt -n "__fish_use_subcommand" -a "help" -d "Show usage"
complete -c bt -n "__fish_use_subcommand; or __fish_seen_subcommand_from forget" \
    -a "(bluetoothctl devices Paired 2>/dev/null | string split -m 2 -f 3 ' ')" \
    -d "Paired Bluetooth"
