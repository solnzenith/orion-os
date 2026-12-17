#!/bin/bash
# Tries Windows apps in a plain Debian container with Orion's own installer and sandbox. Minutes, not a full build.
#   probe.sh            as root: prepare, then run every case below in parallel
#   probe.sh case NAME  as the user
out=/repo/results
if [ "$1" = case ]; then
    n=$2; export HOME=/home/t/$n XDG_RUNTIME_DIR=/run/t/$n USER=t LANG=C.UTF-8 DISPLAY=":$3" ORION_WINEDEBUG=-all; mkdir -p "$HOME/.cache" "$XDG_RUNTIME_DIR/orion-wine"; cd "$HOME" || exit 1
    I=/usr/lib/orion/orion-installer; P=$HOME/.local/share/orion/windows
    shot() { import -window root "$out/$n-$1.jpg"; }
    Xvfb "$DISPLAY" -screen 0 1366x768x24 >/dev/null 2>&1 & sleep 2; openbox >/dev/null 2>&1 &
    # stands in for the systemd socket: writes down links instead of opening them
    python3 -c "
import os,socket
s=socket.socket(socket.AF_UNIX);s.bind(os.environ['XDG_RUNTIME_DIR']+'/orion-wine/link');s.listen()
while 1:
    c,_=s.accept();open('$out/$n-links.txt','ab').write(c.recv(9000)+b'\n')" &
    t=$SECONDS; echo "== $n"; $I setup windows | tail -2; echo "setup $((SECONDS-t))s"
    launch() { e=$(ls "$HOME"/.local/share/applications/win-*.desktop | head -1); cat "$e"; WINEDEBUG=err+all,fixme-all setsid sh -c "$(sed -n 's/^Exec=//p' "$e" | head -1) $1" >"$out/$n-run$2.log" 2>&1 & }
    case $n in
        claude) t=$SECONDS; $I winget Anthropic.Claude | tail -3; echo "install $((SECONDS-t))s"; launch "" 1; for i in 20 40 40; do sleep $i; shot "a$i"; done
            echo "-- processes"; ps -eo rss,args | grep -i '[c]laude' | cut -c1-200 | head; echo "-- files"; find "$P" -path '*claude-code*' -name '*.exe' | head
            /usr/lib/orion/orion-wine wine winebrowser https://example.com/from-wine; sleep 3; cat "$out/$n-links.txt"
            /usr/lib/orion/orion-wine wineserver -k; sleep 2; launch "--no-sandbox --disable-gpu" 2; sleep 45; shot b
            /usr/lib/orion/orion-windows --link 'claude://claude.ai/new'; sleep 10; shot link ;;
        code) $I winget Git.Git | tail -2; b=https://downloads.claude.ai/claude-code-releases; v=$(curl -fsS $b/latest); mkdir -p "$P/drive_c/cc"; curl -fsSL -o "$P/drive_c/cc/claude.exe" "$b/$v/win32-x64/claude.exe"; ls -la "$P/drive_c/cc"
            WINEDEBUG=err+all /usr/lib/orion/orion-wine timeout 120 wine 'C:\cc\claude.exe' --version; echo "claude --version: $?"
            /usr/lib/orion/orion-wine timeout 60 wine 'C:\Program Files\Git\bin\bash.exe' -lc 'git --version; uname -a; ls / | head -5'; echo "git bash: $?"
            /usr/lib/orion/orion-wine timeout 60 wine 'C:\Program Files\Git\cmd\git.exe' --version; echo "git: $?" ;;
        discord) curl -fsSL -o "$HOME/DiscordSetup.exe" 'https://discord.com/api/downloads/distributions/app/installers/latest?channel=stable&platform=win&arch=x64'
            $I inspect "$HOME/DiscordSetup.exe"; t=$SECONDS; $I install "$HOME/DiscordSetup.exe" | tail -3; echo "install $((SECONDS-t))s"; launch "" 1; for i in 25 45 45; do sleep $i; shot "a$i"; done; ps -eo rss,args | grep -i '[d]iscord' | cut -c1-200 | head ;;
        store) C=/usr/lib/orion/orion-catalog; t=$SECONDS; $C shelf home | python3 -c 'import json,sys; d=json.load(sys.stdin); print(len(d),[a["name"] for a in d])'; echo "shelf $((SECONDS-t))s"
            python3 - <<'EOF'
import json, subprocess
C = "/usr/lib/orion/orion-catalog"; picks = json.load(open("/usr/share/orion/windows-apps.json"))["apps"]
have = {a["id"][7:].lower() for c in sorted({p["cat"] for p in picks}) for a in json.loads(subprocess.run([C, "shelf", c], capture_output=True, text=True).stdout)}
print("not in catalogue:", [p["id"] for p in picks if p["id"].lower() not in have])
for p in picks:
    r = subprocess.run([C, "show", p["id"]], capture_output=True, text=True)
    try: d = json.loads(r.stdout.strip().splitlines()[-1]); g = d.get("get") or {}
    except Exception: print("BAD", p["id"], (r.stdout + r.stderr)[-200:]); continue
    print(p["id"], d.get("version"), g.get("type"), g.get("inner"), repr(g.get("quiet")), d.get("blocked") or d.get("error") or "")
for q in ("discord", "vs code", "photoshop", "vlc"): print(q, "->", [a["id"] for a in json.loads(subprocess.run([C, "search", q], capture_output=True, text=True).stdout)][:6])
EOF
            ;;
        several) for a in Notepad++.Notepad++ VideoLAN.VLC 7zip.7zip SumatraPDF.SumatraPDF Telegram.TelegramDesktop Spotify.Spotify Google.Chrome Microsoft.VisualStudioCode Valve.Steam; do t=$SECONDS; echo "-- $a"; timeout 300 $I winget "$a" | tail -1; echo "$((SECONDS-t))s"; done
            $I apps; for e in "$HOME"/.local/share/applications/win-*.desktop; do k=$(basename "$e" .desktop); grep -E '^(Exec|Icon|StartupWMClass)=' "$e"; setsid sh -c "$(sed -n 's/^Exec=//p' "$e" | head -1)" >/dev/null 2>&1 & sleep 22; xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | head -5; shot "$k"; /usr/lib/orion/orion-wine wineserver -k; sleep 2; done ;;
    esac
    exit 0
fi
export DEBIAN_FRONTEND=noninteractive
dpkg --add-architecture i386; apt-get update -q >/dev/null
apt-get install -yq --no-install-recommends wine wine64 wine32:i386 fonts-wine libgl1-mesa-dri libgl1-mesa-dri:i386 libgl1:i386 libgnutls30t64:i386 libfreetype6:i386 mesa-vulkan-drivers fonts-noto-core xvfb openbox xdotool imagemagick bubblewrap icoutils python3 python3-yaml xdg-utils desktop-file-utils curl ca-certificates procps git >/tmp/apt.log 2>&1 || tail -20 /tmp/apt.log
cp -r system/usr/lib/orion /usr/lib/; cp -r system/usr/share/orion /usr/share/; chmod 755 /usr/lib/orion/*; wine --version
useradd -m t; mkdir -p /home/t /run/t "$out" /tmp/.X11-unix; chmod 1777 /tmp/.X11-unix; chown t /home/t /run/t "$out"
d=40; for c in $CASES; do d=$((d+1)); timeout 1500 runuser -u t -- /repo/tests/probe.sh case "$c" $d >"$out/$c.txt" 2>&1 & done; wait
for c in $CASES; do echo "################ $c"; cat "$out/$c.txt"; done
