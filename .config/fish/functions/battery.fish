function battery
    set HW_FILE "/sys/devices/pci0000:00/0000:00:14.3/PNP0C09:00/VPC2004:00/conservation_mode"
    set RAPID_FILE "/sys/devices/pci0000:00/0000:00:14.3/PNP0C09:00/VPC2004:00/rapid_charge"
    set CONF_FILE "/etc/tmpfiles.d/lenovo-conservation.conf"

    if test "$argv[1]" = "80"
        # Turn off Rapid Charge first to reduce heat
        if test -f "$RAPID_FILE"
            echo 0 | sudo tee "$RAPID_FILE" > /dev/null
        end
        
        # Turn on Conservation Mode and make it persistent
        echo 1 | sudo tee "$HW_FILE" > /dev/null
        echo "w $HW_FILE - - - - 1" | sudo tee "$CONF_FILE" > /dev/null
        sudo systemd-tmpfiles --create "$CONF_FILE"
        
        echo "✅ Battery permanently limited to 80%"
        
    else if test "$argv[1]" = "100"
        # Turn off Conservation Mode
        echo 0 | sudo tee "$HW_FILE" > /dev/null
        
        # Turn on Rapid Charge
        if test -f "$RAPID_FILE"
            echo 1 | sudo tee "$RAPID_FILE" > /dev/null
        end
        
        # Remove the persistence file so it doesn't limit on next boot
        sudo rm -f "$CONF_FILE"
        
        echo "🔋 Battery will now charge to 100% (Rapid Charge enabled)"
        
    else
        echo "How to use this command:"
        echo "Type 'battery 80' to limit charge and protect battery."
        echo "Type 'battery 100' to fully charge for travel."
    end
end
