# --- 1. AUTO-START HYPRLAND ON TTY1 LOGIN ---
if status is-login
    if test -z "$WAYLAND_DISPLAY"; and test "$XDG_VTNR" -eq 1
        exec start-hyprland >/dev/null 2>&1
    end
end

# --- 2. SILENT WEB APP LAUNCHER ---
# Defines one lightweight background launcher function, called via abbreviations below.
function webapp
    google-chrome-stable --app="$argv[1]" >/dev/null 2>&1 & disown
end

if status is-interactive
    # --- WEB APP ABBREVIATIONS ---
    # AI & Dev
    abbr -a -- ge "webapp https://gemini.google.com"
    abbr -a -- gpt "webapp https://chatgpt.com"
    abbr -a -- fcc "webapp https://www.freecodecamp.org"
    abbr -a -- gh "webapp https://github.com"

    # Streaming, Music & Wallpapers
    abbr -a -- yt "webapp https://www.youtube.com"
    abbr -a -- jio "webapp https://www.jiohotstar.com"
    abbr -a -- netflix "webapp https://www.netflix.com"
    abbr -a -- spotify "webapp https://open.spotify.com"
    abbr -a -- twitch "webapp https://www.twitch.tv"
    abbr -a -- moe "webapp https://moewalls.com"

    # Shopping
    abbr -a -- fk "webapp https://www.flipkart.com"
    abbr -a -- ajio "webapp https://www.ajio.com"
    abbr -a -- myntra "webapp https://www.myntra.com"
    abbr -a -- amazon "webapp https://www.amazon.in"

    # Socials
    abbr -a -- ig "webapp https://www.instagram.com"
    abbr -a -- wa "webapp https://web.whatsapp.com"
    abbr -a -- discord "webapp https://discord.com/app"
    abbr -a -- x "webapp https://x.com"
    abbr -a -- reddit "webapp https://www.reddit.com"
    abbr -a -- linkedin "webapp https://www.linkedin.com"

    # --- 3. SYSTEM & TERMINAL ABBREVIATIONS ---
    # Core & Editors
    abbr -a -- shortcuts "sudo chattr -i ~/.config/fish/conf.d/99-user-custom.fish && nano ~/.config/fish/conf.d/99-user-custom.fish && sudo chattr +i ~/.config/fish/conf.d/99-user-custom.fish && source ~/.config/fish/conf.d/99-user-custom.fish"
    abbr -a -- reload "source ~/.config/fish/config.fish"
    abbr -a -- c clear
    abbr -a -- h history
    abbr -a -- x exit
    abbr -a -- q exit
    abbr -a -- v nvim
    abbr -a -- vi nvim
    abbr -a -- sv "sudo nvim"
    abbr -a -- n nano

    # Navigation & File Operations
    abbr -a -- .. "cd .."
    abbr -a -- ... "cd ../.."
    abbr -a -- .... "cd ../../.."
    abbr -a -- l "ls -lh"
    abbr -a -- ll "ls -la"
    abbr -a -- la "ls -A"
    abbr -a -- p pwd
    abbr -a -- md "mkdir -p"
    abbr -a -- rd rmdir
    abbr -a -- cp "cp -i"
    abbr -a -- mv "mv -i"
    abbr -a -- rm "rm -i"
    abbr -a -- rmf "rm -rf"
    abbr -a -- cx "chmod +x"
    abbr -a -- chown "sudo chown"

    # Pacman & Paru
    abbr -a -- upd "sudo pacman -Syu"
    abbr -a -- in "sudo pacman -S"
    abbr -a -- rmv "sudo pacman -Rns"
    abbr -a -- search "pacman -Ss"
    abbr -a -- info "pacman -Si"
    abbr -a -- localinfo "pacman -Qi"
    abbr -a -- listorphans "pacman -Qtdq"
    abbr -a -- rmorphans 'sudo pacman -Rns (pacman -Qtdq)'
    abbr -a -- clrcache "sudo pacman -Scc"
    abbr -a -- unlock "sudo rm /var/lib/pacman/db.lck"
    abbr -a -- aupd "paru -Syu"
    abbr -a -- ain "paru -S"
    abbr -a -- armv "paru -Rns"

    # Systemctl & Power
    abbr -a -- sys "sudo systemctl"
    abbr -a -- sysstart "sudo systemctl start"
    abbr -a -- sysstop "sudo systemctl stop"
    abbr -a -- sysres "sudo systemctl restart"
    abbr -a -- sysstat "systemctl status"
    abbr -a -- sysen "sudo systemctl enable --now"
    abbr -a -- sysdis "sudo systemctl disable --now"
    abbr -a -- jour "sudo journalctl -xe"
    abbr -a -- jourf "sudo journalctl -f"
    abbr -a -- sd "shutdown now"
    abbr -a -- rb reboot
    abbr -a -- sus "systemctl suspend"
    abbr -a -- bios "systemctl reboot --firmware-setup"

    # Git
    abbr -a -- g git
    abbr -a -- gs "git status"
    abbr -a -- ga "git add ."
    abbr -a -- gaa "git add --all"
    abbr -a -- gc "git commit -m"
    abbr -a -- gca "git commit -am"
    abbr -a -- gp "git push"
    abbr -a -- gpl "git pull"
    abbr -a -- gb "git branch"
    abbr -a -- gco "git checkout"
    abbr -a -- gcb "git checkout -b"
    abbr -a -- gl "git log --oneline --graph"
    abbr -a -- gd "git diff"
    abbr -a -- gst "git stash"
    abbr -a -- gstp "git stash pop"
    abbr -a -- gcl "git clone"

    # Utilities
    abbr -a -- df "df -h"
    abbr -a -- free "free -h"
    abbr -a -- top btop
    abbr -a -- ports "sudo netstat -tulanp"
    abbr -a -- ping "ping -c 5"
    abbr -a -- myip "curl ifconfig.me"
    abbr -a -- wget "wget -c"
    abbr -a -- grep "grep --color=auto"
    abbr -a -- tarx "tar -xvf"
    abbr -a -- tarc "tar -cvf"
    abbr -a -- ft fastfetch
    abbr -a -- f fastfetch
end
