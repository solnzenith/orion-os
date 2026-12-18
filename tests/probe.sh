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
    case $n in *-open) export NOBOX=1 ;; esac
    case $n in
        claude|claude-open) t=$SECONDS; $I winget Anthropic.Claude | tail -3; echo "install $((SECONDS-t))s"; launch "" 1; for i in 10 30 50; do sleep $i; shot "a$i"; done
            echo "-- processes"; ps -eo rss,args | grep -i '[c]laude.exe' | cut -c1-200 | head; echo "-- files"; find "$P" -path '*claude-code*' -name '*.exe' | head
            /usr/lib/orion/orion-wine wine winebrowser https://example.com/from-wine; sleep 3; cat "$out/$n-links.txt"
            /usr/lib/orion/orion-wine wineserver -k; sleep 2; launch "--no-sandbox --disable-gpu" 2; sleep 45; shot b
            /usr/lib/orion/orion-windows --link 'claude://claude.ai/new'; sleep 10; shot link ;;
        code|code-open) $I winget Git.Git | tail -2; b=https://downloads.claude.ai/claude-code-releases; v=$(curl -fsS $b/latest); mkdir -p "$P/drive_c/cc"; curl -fsSL -o "$P/drive_c/cc/claude.exe" "$b/$v/win32-x64/claude.exe"; ls -la "$P/drive_c/cc"
            WINEDEBUG=err+all /usr/lib/orion/orion-wine timeout 120 wine 'C:\cc\claude.exe' --version; echo "claude --version: $?"
            /usr/lib/orion/orion-wine timeout 60 wine 'C:\Program Files\Git\bin\bash.exe' -lc 'git --version; uname -a; ls / | head -5'; echo "git bash: $?"
            for c in 'exit 0' 'echo one; echo two' 'echo $(echo sub)' '/usr/bin/true; echo after' '/usr/bin/uname -a' 'ls /; echo end' 'for i in 1 2 3 4 5; do /usr/bin/echo $i; done'; do /usr/lib/orion/orion-wine timeout 60 wine 'C:\Program Files\Git\bin\bash.exe' -c "$c" 2>&1 | grep -viE 'cygwin|FAST_CWD|^$' | tr '\n' ' '; echo "<- $c: ${PIPESTATUS[0]}"; done
            /usr/lib/orion/orion-wine timeout 60 wine 'C:\Program Files\Git\cmd\git.exe' --version; echo "git: $?" ;;
        discord|discord-open) curl -fsSL -o "$HOME/DiscordSetup.exe" 'https://discord.com/api/downloads/distributions/app/installers/latest?channel=stable&platform=win&arch=x64'
            $I inspect "$HOME/DiscordSetup.exe"; t=$SECONDS; $I install "$HOME/DiscordSetup.exe" | tail -3; echo "install $((SECONDS-t))s"; launch "" 1; for i in 25 45 45; do sleep $i; shot "a$i"; done; ps -eo rss,args | grep -i '[d]iscord.exe' | cut -c1-200 | head; du -sh "$P" ;;
        use-claude|use-discord)   # install it, then click its icon, as a person does
            if [ "$n" = use-claude ]; then $I winget Anthropic.Claude | tail -1; k=claude; else
                curl -fsSL -o "$HOME/DiscordSetup.exe" 'https://discord.com/api/downloads/distributions/app/installers/latest?channel=stable&platform=win&arch=x64'; t=$SECONDS; $I install "$HOME/DiscordSetup.exe" | tail -1; echo "install $((SECONDS-t))s"; k=discord; ls -la "$P"/drive_c/users/*/AppData/Local/Discord; fi
            if [ "$n" = use-discord ]; then for s in 10 20 30; do sleep $s; shot "first$s"; echo "first$s windows: $(xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | tr '\n' '|')"; done; ps -eo args | grep -iE 'discord|update' | grep -v grep | cut -c1-200 | sort | uniq -c | head; find "$P/drive_c/users" -name 'SquirrelSetup.log' -exec cat {} + | cut -c1-220 | tail -45; /usr/lib/orion/orion-wine wineserver -k; sleep 2; fi
            look() { shot "$1"; echo "$1: $(xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | tr '\n' '|') graphics stops: $(grep -c 'GPU process exited' "$out/$n-run$r.log") memory: $(for p in $(pgrep -f "$k"); do awk '/^Pss:/{print $2}' /proc/$p/smaps_rollup 2>/dev/null; done | awk '{s+=$1} END{print int(s/1024)}') MB, $(for p in $(pgrep -f "$k"); do awk '/^ksm_merging_pages/{print $2}' /proc/$p/ksm_stat 2>/dev/null; done | awk '{s+=$1} END{print int(s/256)}') MB of it shared pages"; }
            for r in 1 2; do launch "" $r; w=0; for s in 8 12 20 20 30 30; do w=$((w+s)); sleep $s; look "r$r-$w"; [ $r = 2 ] && [ $w -ge 40 ] && break; done; ps -eo args | grep -i "$k" | grep -v grep | cut -c1-230 | sort | uniq -c | head -12; /usr/lib/orion/orion-wine wineserver -k; sleep 3; done
            find "$P/drive_c/users" -name '*updater*.log' -exec tail -25 {} + | cut -c1-330 ;;
        odd)    # the installers that give up: what do they say?
            for a in Notion.Notion AnyDesk.AnyDesk Google.Chrome; do echo "-- $a"; t=$SECONDS; (sleep 14; shot "$a-14"; echo "   at 14s: $(xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | tr '\n' '|')"; ps -eo args | grep '[.]exe' | cut -c1-260 | sort -u | head -12; sleep 14; shot "$a-28") & ORION_WINEDEBUG=err+all,fixme-all,+msi timeout 300 $I winget "$a" | tail -1; echo "$((SECONDS-t))s"; wait $!; cp "$HOME/.local/share/orion/windows-install.log" "$out/$n-log-$a.txt"; grep -vE '^[0-9a-f]+:(trace|warn)' "$out/$n-log-$a.txt" | tail -12 | cut -c1-260; done
            ls "$P/drive_c/Program Files" "$P/drive_c/Program Files (x86)" "$P"/drive_c/users/t/AppData/Local "$P"/drive_c/users/t/AppData/Local/Programs
            for e in "$HOME"/.local/share/applications/win-*.desktop; do k=$(basename "$e" .desktop); sed -n 's/^Exec=//p' "$e"; setsid sh -c "$(sed -n 's/^Exec=//p' "$e" | head -1)" >"$out/$n-run-$k.log" 2>&1 & sleep 30; echo "$k: $(xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | tr '\n' '|')"; shot "$k"; /usr/lib/orion/orion-wine wineserver -k; sleep 2; done ;;
        spotify)   # it closes at once: which way of starting keeps it open?
            pulseaudio --start --exit-idle-time=-1 --load="module-null-sink" 2>&1 | tail -2; ls "$XDG_RUNTIME_DIR/pulse"
            timeout 300 $I winget Telegram.TelegramDesktop | tail -1; timeout 300 $I winget Spotify.Spotify | tail -1; sleep 5; /usr/lib/orion/orion-wine wineserver -k; sleep 2
            python3 - <<'PY'
import importlib.machinery, importlib.util
l = importlib.machinery.SourceFileLoader("oi", "/usr/lib/orion/orion-installer"); m = importlib.util.module_from_spec(importlib.util.spec_from_loader("oi", l)); l.exec_module(m)
for k, p in m.links().items(): r = m.read_lnk(p); print("link", k, r, m.unix_path(r["target"]))
PY
            d="$P/drive_c/users/t/AppData/Roaming/Spotify"; ls "$d" | tr '\n' ' '; file "$d/Spotify.exe"; cd "$d"; i=0
            for v in "--disable-gpu" ""; do i=$((i+1))
                (cd "$d"; ORION_SHARE="$d/Spotify.exe" WINEDEBUG=err+all,fixme+all,+process,+seh,+loaddll,+pid,+timestamp timeout 60 /usr/lib/orion/orion-wine wine "$d/Spotify.exe" $v >"$out/$n-v$i.log" 2>&1; echo "   ended with $?") & sleep 35
                echo "v$i [$v]: $(xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | tr '\n' '|') $(ps -eo args | grep -c '[S]potify.exe') processes"; shot "v$i"; /usr/lib/orion/orion-wine wineserver -k; sleep 3; tail -c 400000 "$out/$n-v$i.log" >"$out/x"; mv "$out/x" "$out/$n-v$i.log"
                grep -iE 'code=|exception|NtTerminate|err:|CreateProcessInternal' "$out/$n-v$i.log" | cut -c1-230 | tail -14; done
            find "$P/drive_c/users/t/AppData/Local/Spotify" -maxdepth 2 | head -20 ;;
        rest)   # the ones that didn't show a window, with longer to do it
            for a in Spotify.Spotify AnyDesk.AnyDesk Valve.Steam Telegram.TelegramDesktop; do echo "-- $a"; timeout 300 $I winget "$a" 2>&1 | tail -4 | cut -c1-600; done
            for e in "$HOME"/.local/share/applications/win-*.desktop; do k=$(basename "$e" .desktop); grep -E '^Exec=' "$e"; setsid sh -c "$(sed -n 's/^Exec=//p' "$e" | head -1)" >"$out/$n-run-$k.log" 2>&1 &
                for s in 20 40 60; do sleep 20; echo "$k at ${s}s: $(xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | tr '\n' '|')"; shot "$k-$s"; done
                ps -eo args | grep '[.]exe' | cut -c1-200 | sort | uniq -c | head -12; grep -iE 'err:|exception|fatal' "$out/$n-run-$k.log" | cut -c1-200 | sort | uniq -c | sort -rn | head -8; /usr/lib/orion/orion-wine wineserver -k; sleep 2; done ;;
        size)   # how much room this Wine takes in the ISO, as it comes and without debugging data
            for d in /opt/wine-*; do du -sh "$d" "$d"/lib/wine/* "$d"/lib*/*.so* 2>/dev/null | sort -h | tail -8; echo "packed: $(tar -C / -c "${d#/}" | zstd -15 -T0 -q | wc -c)"
                cp -a "$d" "$HOME/w"; find "$HOME/w" -type f \( -name '*.dll' -o -name '*.exe' -o -name '*.drv' -o -name '*.sys' -o -name '*.ocx' -o -name '*.cpl' \) -path '*x86_64-windows*' -exec x86_64-w64-mingw32-strip --strip-debug {} + 2>&1 | tail -2
                find "$HOME/w" -type f -path '*i386-windows*' -exec i686-w64-mingw32-strip --strip-debug {} + 2>&1 | tail -2; find "$HOME/w" -type f \( -name '*.so*' -o -path '*/bin/*' \) -exec strip --strip-unneeded {} + 2>/dev/null; rm -rf "$HOME"/w/include "$HOME"/w/share/man; find "$HOME/w" -name '*.a' -delete
                du -sh "$HOME/w" "$HOME"/w/lib/wine/*; echo "packed, stripped: $(tar -C "$HOME" -c w | zstd -15 -T0 -q | wc -c)"; "$HOME/w/bin/wine" --version; "$HOME/w/bin/wine" cmd /c echo stripped-works; done
            dpkg-query -W -f '${Installed-Size} ${Package}:${Architecture}\n' | grep ':i386' | sort -n | tail -12; dpkg-query -W -f '${Installed-Size} ${Package}:${Architecture}\n' | grep ':i386' | awk '{s+=$1} END{print s, "KB in 32-bit packages"}'; p=$(dpkg -l | awk '/^ii +(lib)?wine/{print $2}'); dpkg -L $p | while read -r f; do [ -f "$f" ] && echo "$f"; done | sort -u | tar -c -T - 2>/dev/null | zstd -15 -T0 -q | wc -c ;;
        real-discord)   # Discord's own installer, untouched
            curl -fsSL -o "$HOME/Downloads/DiscordSetup.exe" --create-dirs 'https://discord.com/api/downloads/distributions/app/installers/latest?channel=stable&platform=win&arch=x64'; W=/usr/lib/orion/orion-wine
            (cd "$HOME/Downloads" && exec setsid $W wine "$HOME/Downloads/DiscordSetup.exe") >"$out/$n-run-real.log" 2>&1 &
            for i in 20 30 40 60; do sleep $i; shot "t$i"; echo "$i: $(xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | tr '\n' '|')"; done; ls -la "$P"/drive_c/users/*/AppData/Local/Discord "$P"/drive_c/users/*/AppData/Local/SquirrelTemp 2>/dev/null; find "$P/drive_c/users" \( -name 'SquirrelSetup.log' -o -name '*updater*.log' \) -exec tail -20 {} + | cut -c1-260 ;;
        fresh-claude|fresh-discord)   # each setting on a first start, as a new user meets it
            if [ "$n" = fresh-claude ]; then $I winget Anthropic.Claude | tail -1; x=claude.exe; k=Claude; else
                curl -fsSL -o "$HOME/DiscordSetup.exe" 'https://discord.com/api/downloads/distributions/app/installers/latest?channel=stable&platform=win&arch=x64'; $I install "$HOME/DiscordSetup.exe" | tail -1; x=Discord.exe; k=discord; fi
            exe=$(find "$P/drive_c/users" -path '*/app-*' -iname "$x" | head -1); W=/usr/lib/orion/orion-wine
            fresh() { v=$1; shift; find "$P/drive_c/users" -maxdepth 5 -path "*AppData/*/$k" -not -path "*/Local/Discord" -type d -prune -exec rm -rf {} +; echo "== $v: $*"; t=$SECONDS
                (cd "$(dirname "$exe")" && ORION_SHARE="$exe" WINEDEBUG=-all exec setsid $W wine "$exe" "$@") >"$out/$n-run-$v.log" 2>&1 &
                for s in $(seq 60); do sleep 0.5; w=$(xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | tr '\n' '|'); [ -n "$w" ] && break; done; echo "   first window after $((SECONDS-t))s: $w"
                sleep 25; shot "$v"; echo "   windows: $(xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | tr '\n' '|') graphics stops: $(grep -c 'GPU process exited' "$out/$n-run-$v.log") processes: $(ps -eo args | grep -ic "[${x%"${x#?}"}]${x#?}") memory: $(ps -eo rss,args | grep -i "[${x%"${x#?}"}]${x#?}" | awk '{s+=$1} END{print int(s/1024)}') MB"; tail -4 "$out/$n-run-$v.log" | cut -c1-200; $W wineserver -k; sleep 2; }
            ls -la "$(dirname "$(dirname "$exe")")"
fresh nogpu --disable-gpu; fresh nogpu-again --disable-gpu; fresh noraster --disable-gpu --disable-software-rasterizer; fresh comp --disable-gpu-compositing; fresh inproc --in-process-gpu --disable-gpu; fresh noglx --use-gl=disabled ;;
        why-claude|why-discord)   # which setting, if any, keeps it open, and what exactly ends it
            if [ "$n" = why-claude ]; then $I winget Anthropic.Claude | tail -1; x=claude.exe; else
                curl -fsSL -o "$HOME/DiscordSetup.exe" 'https://discord.com/api/downloads/distributions/app/installers/latest?channel=stable&platform=win&arch=x64'; $I install "$HOME/DiscordSetup.exe" | tail -1; x=Discord.exe; fi
            exe=$(find "$P/drive_c/users" -path '*/app-*' -iname "$x" | head -1); echo "$exe"; W=/usr/lib/orion/orion-wine
            try() { v=$1; dbg=$2; shift 2; echo "== $v: $*"; (cd "$(dirname "$exe")" && WINEDEBUG=$dbg ORION_SHARE="$exe" exec setsid $W wine "$exe" "$@") >"$out/$n-run-$v.log" 2>&1 &
                for s in 10 15; do sleep $s; echo "   alive: $(ps -eo args | grep -ic "[${x%"${x#?}"}]${x#?}") windows: $(xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | tr '\n' '|')"; done; shot "$v"; $W wineserver -k; sleep 2; }
            try plain -all
            try nosandbox -all --no-sandbox
            try nodcomp -all --no-sandbox --disable-direct-composition
            try nogpu -all --no-sandbox --disable-gpu
            xwininfo -root -tree 2>/dev/null | head -40
            # every Windows call is far too much to keep: hold the last ones per thread and write them down when the app stops itself
            (cd "$(dirname "$exe")" && WINEDEBUG=+relay,+seh,+timestamp ORION_SHARE="$exe" timeout 150 $W wine "$exe" --no-sandbox 2>&1) | python3 -c "
import sys,re,collections
q=collections.defaultdict(lambda: collections.deque(maxlen=160)); n=0
for l in sys.stdin.buffer:
    l=l.decode('utf-8','replace'); m=re.match(r'[\d.]+:(?:[0-9a-f]+:)?([0-9a-f]{4}):',l)
    if not m: continue
    q[m[1]].append(l[:260])
    if 'code=80000003' in l and 'dispatch_exception' in l:
        n+=1; print('=== stop',n,'thread',m[1]); sys.stdout.writelines(q[m[1]]); q[m[1]].clear(); sys.stdout.flush()
        if n>3: break
" >"$out/$n-run-relay.log" 2>&1; $W wineserver -k; tail -70 "$out/$n-run-relay.log" | cut -c1-230
            find "$P/drive_c/users" \( -path '*Claude/logs/*' -o -path '*discord/logs/*' \) -type f -size -300k | while read -r f; do cp "$f" "$out/$n-log-$(basename "$f").txt"; echo "---- $f"; tail -25 "$f" | cut -c1-300; done ;;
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
        opera)   # its own installer stops with code 3: does the complete package work without it?
            echo "search: $(/usr/lib/orion/orion-catalog search OperaGX | head -c 600)"
            t=$SECONDS; timeout 600 $I winget Opera.OperaGX | grep -v '"progress": 0' | cut -c1-300; echo "install $((SECONDS-t))s"
            e=$(ls "$HOME"/.local/share/applications/win-*.desktop | head -1); cat "$e"; x=$(sed -n 's/^X-Orion-Folder=//p' "$e"); ls -la "$x" | head -70; du -sh "$x"; cat "$HOME/Documents/Orion reports/"*.txt 2>/dev/null | head -60
            launch "" 1; for i in 15 20 25; do sleep $i; shot "a$i"; echo "$i: $(xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | tr '\n' '|')"; done; ps -eo args | grep -i '[o]pera' | cut -c1-260 | head; tail -30 "$out/$n-run1.log" | cut -c1-220 ;;
        several) for a in Notepad++.Notepad++ 7zip.7zip Telegram.TelegramDesktop Spotify.Spotify Google.Chrome Microsoft.VisualStudioCode Valve.Steam Notion.Notion AnyDesk.AnyDesk; do t=$SECONDS; echo "-- $a"; timeout 300 $I winget "$a" | tail -1 | cut -c1-300; echo "$((SECONDS-t))s"; tail -4 "$HOME/.local/share/orion/windows-install.log"; done
            $I apps; for e in "$HOME"/.local/share/applications/win-*.desktop; do k=$(basename "$e" .desktop); grep -E '^(Exec|Icon|StartupWMClass)=' "$e"; setsid sh -c "$(sed -n 's/^Exec=//p' "$e" | head -1)" >/dev/null 2>&1 & sleep 22; xdotool search --onlyvisible --name . getwindowname 2>/dev/null | sort -u | head -5; shot "$k"; /usr/lib/orion/orion-wine wineserver -k; sleep 2; done ;;
    esac
    exit 0
fi
export DEBIAN_FRONTEND=noninteractive
dpkg --add-architecture i386; WINEPKG="wine wine64 wine32:i386"; apt-get update -q >/dev/null
case $FLAVOUR in stable|devel|staging)
    apt-get install -yq --no-install-recommends curl ca-certificates gpg >/dev/null 2>&1; curl -fsSL https://dl.winehq.org/wine-builds/winehq.key | gpg --dearmor -o /usr/share/keyrings/winehq.gpg
    echo 'deb [signed-by=/usr/share/keyrings/winehq.gpg arch=amd64,i386] https://dl.winehq.org/wine-builds/debian trixie main' >/etc/apt/sources.list.d/winehq.list
    apt-get update -q >/dev/null; WINEPKG="wine-$FLAVOUR wine-$FLAVOUR-amd64" ;;
esac
apt-get install -yq --no-install-recommends $WINEPKG fonts-wine libgl1-mesa-dri libgl1-mesa-dri:i386 libgl1:i386 libgnutls30t64:i386 libfreetype6:i386 mesa-vulkan-drivers fonts-noto-core pulseaudio xvfb openbox xdotool x11-utils imagemagick bubblewrap 7zip zstd binutils binutils-mingw-w64-x86-64 binutils-mingw-w64-i686 icoutils python3 python3-yaml util-linux xdg-utils desktop-file-utils curl ca-certificates procps git >/tmp/apt.log 2>&1 || tail -20 /tmp/apt.log
m=11.3.0; [ "$FLAVOUR" = stable ] && m=10.4.1; [ "$FLAVOUR" = deb ] && m=9.4.0; mkdir -p /usr/share/wine/mono /usr/share/wine/gecko
curl -fsSL "https://dl.winehq.org/wine/wine-mono/$m/wine-mono-$m-x86.msi" -o "/usr/share/wine/mono/wine-mono-$m-x86.msi"; for a in x86 x86_64; do curl -fsSL "https://dl.winehq.org/wine/wine-gecko/2.47.4/wine-gecko-2.47.4-$a.msi" -o "/usr/share/wine/gecko/wine-gecko-2.47.4-$a.msi"; done
cp -r system/usr/lib/orion /usr/lib/; cp -r system/usr/share/orion /usr/share/; chmod 755 /usr/lib/orion/*; PATH=/opt/wine-$FLAVOUR/bin:$PATH wine --version; dpkg-query -W -f '${Installed-Size} ${Package}:${Architecture}\n' | grep -i wine; ls /opt/wine-*/lib/wine 2>/dev/null
[ "$FLAVOUR" = deb ] || { chmod 755 iso/slim-wine.sh; iso/slim-wine.sh /opt/wine-$FLAVOUR; }
# "open" cases run without the sandbox, to tell its effects from Wine's
mv /usr/lib/orion/orion-wine /usr/lib/orion/orion-wine.real
printf '#!/bin/sh\nif [ -n "$NOBOX" ]; then export WINEPREFIX="$HOME/.local/share/orion/windows" WINEDLLOVERRIDES=winemenubuilder.exe=d; for d in /opt/wine-*/bin; do [ -d "$d" ] && PATH=$d:$PATH; done; exec "$@"; fi\nexec /usr/lib/orion/orion-wine.real "$@"\n' >/usr/lib/orion/orion-wine; chmod 755 /usr/lib/orion/orion-wine; sed -i "s/winemenubuilder.exe=d/winemenubuilder.exe=d/" /usr/lib/orion/orion-wine /usr/lib/orion/orion-wine.real
for k in "advisor_mode scan-time" "advisor_target_scan_time 60" "advisor_max_cpu 25" "run 1"; do echo "${k#* }" >/sys/kernel/mm/ksm/${k% *}; done; uname -r; cp system/etc/apt/preferences.d/orion-wine /etc/apt/preferences.d/; apt-cache policy wine-devel wine-devel-i386:i386 | grep -E "wine|Candidate|990"; useradd -m t; mkdir -p /home/t /run/t "$out" /tmp/.X11-unix; chmod 1777 /tmp/.X11-unix; chown t /home/t /run/t "$out"
d=40; for c in $CASES; do d=$((d+1)); timeout 900 runuser -u t -- /repo/tests/probe.sh case "$c" $d >"$out/$c.txt" 2>&1 & done; wait
for c in $CASES; do mv "$out/$c.txt" "$out/$FLAVOUR-$c.txt"; for f in "$out/$c"-*; do [ -e "$f" ] && mv "$f" "$out/$FLAVOUR-${f##*/}"; done; done
for c in $CASES; do c=$FLAVOUR-$c; echo "################ $c"; cat "$out/$c.txt"; done
