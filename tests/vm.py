#!/usr/bin/env python3
"""Boots the ISO in QEMU, drives it over a root serial shell and QMP, and saves screenshots and measurements."""
import base64, json, os, pathlib, re, socket, subprocess, sys, time
build, out = pathlib.Path("build"), pathlib.Path("results"); out.mkdir(exist_ok=True)
report, T0 = [], time.time()
def log(*a):
    s = f"[{time.time() - T0:6.1f}] " + " ".join(map(str, a)); print(s, flush=True); report.append(s); (out / "report.txt").write_text("\n".join(report) + "\n")

class VM:
    def __init__(self, args, name, mem=2048):
        self.name = name; self.n = 0
        qmp, ser = f"/tmp/qmp-{name}", f"/tmp/ser-{name}"
        for s in (qmp, ser): pathlib.Path(s).unlink(missing_ok=True)
        base = ["qemu-system-x86_64", "-enable-kvm", "-cpu", "host", "-smp", "2", "-m", str(mem), "-vga", "none", "-device", "virtio-vga,xres=1366,yres=768", "-display", "none", "-device", "qemu-xhci", "-device", "usb-tablet", "-device", "usb-kbd",
                "-nic", "user,model=virtio-net-pci", "-audiodev", "none,id=a", "-device", "intel-hda", "-device", "hda-duplex,audiodev=a", "-qmp", f"unix:{qmp},server,nowait", "-serial", f"unix:{ser},server,nowait"]
        self.p = subprocess.Popen(base + args, stderr=open(out / f"{name}-qemu.txt", "wb")); self.t = time.time(); time.sleep(1.5)
        self.q = socket.socket(socket.AF_UNIX); self.q.connect(qmp); self.qf = self.q.makefile("rw"); self.qf.readline(); self.qmp("qmp_capabilities")
        self.s = socket.socket(socket.AF_UNIX); self.s.connect(ser); self.buf = b""
    def qmp(self, cmd, **a):
        self.qf.write(json.dumps({"execute": cmd, "arguments": a}) + "\n"); self.qf.flush()
        while True:
            r = json.loads(self.qf.readline())
            if "return" in r or "error" in r: return r
    def shot(self, label):
        self.n += 1; f = out / f"{self.name}-{self.n:02d}-{label}.png"
        self.qmp("screendump", filename=str(f.resolve()), format="png"); return f
    def keys(self, *ks): self.qmp("send-key", keys=[{"type": "qcode", "data": k} for k in ks]); time.sleep(0.15)
    def type(self, text):
        m = {"\t": "tab", "\n": "ret", " ": "spc", ".": "dot", "-": "minus", "/": "slash", "*": ("shift", "8"), "+": ("shift", "equal")}
        for c in text: k = m.get(c, ("shift", c.lower()) if c.isupper() else c); self.keys(*(k if isinstance(k, tuple) else (k,)))
    def move(self, x, y): self.qmp("input-send-event", events=[{"type": "abs", "data": {"axis": a, "value": int(v * 32767)}} for a, v in (("x", x / 1366), ("y", y / 768))]); time.sleep(0.12)
    def click(self, x, y, b="left"):
        self.move(x, y)
        for d in (True, False): self.qmp("input-send-event", events=[{"type": "btn", "data": {"down": d, "button": b}}]); time.sleep(0.08)
    def read(self, until, timeout):
        end = time.time() + timeout; self.s.settimeout(1)
        while until not in self.buf:
            if time.time() > end: return None
            try: d = self.s.recv(65536)
            except socket.timeout: continue
            if not d: return None
            self.buf += d
        i = self.buf.index(until) + len(until); r, self.buf = self.buf[:i], self.buf[i:]; return r
    def sh(self, cmd, timeout=60):
        """Run as root in the guest; returns (code, output)."""
        tag = f"T{int(time.time() * 1000) % 10 ** 9}"; b = base64.b64encode(cmd.encode()).decode(); self.buf = b""
        self.s.sendall(f"echo {b} > /tmp/c.b64; base64 -d /tmp/c.b64 > /tmp/c.sh; timeout {timeout} bash /tmp/c.sh > /tmp/c.out 2>&1; R=$?; echo; echo \"B{tag}\"\"E\"; base64 /tmp/c.out; echo \"{tag}\"\"E$R;\"\n".encode()) if len(b) < 3000 else self.big(b, tag, timeout)
        if self.read(f"B{tag}E".encode(), timeout + 20) is None: return 255, "<no answer>"
        body = self.read(f"\n{tag}E".encode(), 60); rest = self.read(b";", 5)
        if body is None: return 255, "<cut off>"
        raw = re.sub(rb"\x1b\[[0-9;?]*[a-zA-Z]", b"", body.rsplit(b"\n", 1)[0])
        try: text = base64.b64decode(b"".join(re.findall(rb"^[A-Za-z0-9+/=]+\s*$", raw, re.M)).replace(b"\r", b"").replace(b"\n", b"")).decode("utf-8", "replace")
        except Exception as e: text = f"<undecodable {e}>"
        return int(re.sub(rb"\D", b"", rest or b"255") or 255), text
    def big(self, b, tag, timeout):
        self.s.sendall(b"rm -f /tmp/c.b64\n")
        for i in range(0, len(b), 900): self.s.sendall(f"echo {b[i:i + 900]} >> /tmp/c.b64\n".encode()); time.sleep(0.02)
        self.s.sendall(f"base64 -d /tmp/c.b64 > /tmp/c.sh; timeout {timeout} bash /tmp/c.sh > /tmp/c.out 2>&1; R=$?; echo; echo \"B{tag}\"\"E\"; base64 /tmp/c.out; echo \"{tag}\"\"E$R;\"\n".encode())
    USER = 'u=${U:-orion}; i=$(id -u $u); e=$(tr "\\0" "\\n" </proc/$(pgrep -u $u -x quickshell | head -1)/environ | grep -E "^(LANG|WAYLAND_DISPLAY|DISPLAY|XDG_[A-Z_]+|DBUS_SESSION_BUS_ADDRESS|QT_[A-Z_]+|XCURSOR_[A-Z]+)="); cd /home/$u; exec runuser -u $u -- env HOME=/home/$u USER=$u PATH=/usr/local/bin:/usr/bin:/bin $e bash -c "$C"'
    def user(self, cmd, timeout=60): return self.sh("C=" + "'" + cmd.replace("'", "'\\''") + "'\n" + self.USER, timeout)
    def stop(self):
        try: self.qmp("quit")
        except Exception: pass
        try: self.p.wait(10)
        except Exception: self.p.kill()
    def ready(self, timeout=240):
        end = time.time() + timeout
        while time.time() < end:
            try: self.s.settimeout(5); self.s.sendall(b"\n"); time.sleep(1); self.buf = b""; self.s.sendall(b"echo up$((40+2))\n")
            except socket.timeout: break   # nobody is reading: it never got that far
            if self.read(b"up42", 3): self.s.sendall(b"stty -echo cols 400; PS1=; PS2=\n"); time.sleep(0.3); return True
        self.shot("stuck"); raise SystemExit(f"{self.name}: the system never started")

APPEND = "boot=live components quiet splash loglevel=3 systemd.show_status=false vt.global_cursor_default=0 username=orion user-fullname=Orion hostname=orion plymouth.ignore-serial-consoles systemd.debug_shell=ttyS0"
def check(label, res, show=12):
    c, t = res; log(("PASS " if c == 0 else "FAIL ") + label); [log("    " + l[:260]) for l in t.strip().splitlines()[-show:]]; return c == 0

def overlay(v):
    """Lay this commit's files over an older ISO, for quick trials."""
    if os.environ.get("APPLY_OVERLAY") != "1": return
    srv = subprocess.Popen(["python3", "-m", "http.server", "8098", "-d", str(build)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    check("overlay applied", v.sh("until curl -fs http://10.0.2.2:8098/overlay.tar.gz -o /tmp/o.tgz; do sleep 1; done; systemctl stop greetd; tar -C / -xzf /tmp/o.tgz; chmod 755 /usr/lib/orion/* /usr/bin/orion-*; systemctl --global enable orion-link.socket; systemctl daemon-reload; systemd-tmpfiles --create orion.conf; systemctl restart NetworkManager; (apt-get update -q; apt-get install -yq python3-yaml) >/dev/null 2>&1; /usr/lib/orion/orion-live; rm -f /run/greetd.run; systemctl start greetd", 240)); srv.terminate()

def boot(name, mem=4096, disk="26G", extra=(), direct=True):
    """A PC running Orion from the ISO, with a disk to keep things on."""
    args = ["-kernel", str(build / "vmlinuz"), "-initrd", str(build / "initrd"), "-append", APPEND + (" persistence" if disk else ""), "-cdrom", str(next(build.glob("*.iso"))), *extra]
    if not direct: args = args[6:]   # through the real boot menu
    if disk:
        img, conf = pathlib.Path(f"/tmp/{name}.img"), pathlib.Path(f"/tmp/{name}-conf"); conf.mkdir(exist_ok=True); (conf / "persistence.conf").write_text("/ union\n")
        subprocess.run(["truncate", "-s", disk, str(img)], check=True); subprocess.run(["mkfs.ext4", "-q", "-L", "persistence", "-d", str(conf), str(img)], check=True)
        args += ["-drive", f"file={img},format=raw,if=virtio,cache=unsafe"]
    v = VM(args, name, mem); time.sleep(0 if direct else 30); log("serial shell:", v.ready()); overlay(v)
    for _ in range(60):
        if v.sh("pgrep -u orion -x quickshell")[0] == 0: break
        time.sleep(1)
    time.sleep(5); v.user("pkill -f 'orion-app welcome'"); return v

def live():
    v = VM(["-kernel", str(build / "vmlinuz"), "-initrd", str(build / "initrd"), "-append", APPEND, "-cdrom", str(next(build.glob("*.iso")))], "live")
    for i in range(5): time.sleep(1.6); v.shot(f"boot{i}")
    log("serial shell:", v.ready()); overlay(v)
    up = False
    for _ in range(60):
        if v.sh("pgrep -u orion -x quickshell")[0] == 0: up = True; break
        time.sleep(1)
    log(f"desktop process up {time.time() - v.t:.0f}s after power on" if up else "FAIL the desktop never started"); time.sleep(6); v.shot("desktop")
    check("sign-in service log", v.sh("journalctl -b --no-pager -o cat -u greetd -u orion-live -u live-config | tail -25; systemctl is-active greetd"), 26)
    check("system errors", v.sh("journalctl -b --no-pager -p 3 -o short-monotonic | tail -25"), 25)
    if not up:
        check("session files", v.sh("cat /etc/greetd/config.toml; getent passwd | tail -4; ls -la /run/orion-greeter; cat /run/orion-greeter/log; cat /run/user/*/wayfire.log | tail -40; cat /run/user/*/orion-shell.log | tail -40"), 90); v.stop(); return
    (out / "desktop-ok").write_text("yes\n")
    if "smoke" in sys.argv: check("idle memory", v.sh("free -m")); check("shell log", v.user("tail -20 $XDG_RUNTIME_DIR/orion-shell.log"), 20); v.stop(); return
    check("boot time", v.sh("systemd-analyze; systemd-analyze blame | head -12"), 14)
    check("shell answers", v.user("/usr/lib/orion/orion-ipc state"))
    check("shell log", v.user("tail -40 $XDG_RUNTIME_DIR/orion-shell.log"), 40)
    check("wayfire log", v.user("grep -iE 'error|fail|could not|EE ' $XDG_RUNTIME_DIR/wayfire.log | head -20; true"), 20)
    time.sleep(8); check("idle memory", v.sh("pkill -f 'orion-app welcome'; sleep 4; free -m; ps -eo rss,comm --sort=-rss | head -14"), 20)
    check("what the shell's memory is", v.sh("p=$(pgrep -u orion -x quickshell | head -1); awk '/^[0-9a-f]+-/{n=$6} /^Pss:/{s[n]+=$2} END{for(k in s) print s[k], k}' /proc/$p/smaps | sort -rn | head -14; grep -E 'Pss|Anon|Swap' /proc/$p/smaps_rollup; cat /proc/loadavg; top -b -n 2 -d 3 | grep -E 'quickshell|wayfire|Cpu' | tail -3"), 28)
    check("nothing listens on the network", v.sh("ss -Hltunp; ! ss -Hltn | awk '{print $4}' | grep -vE '^(127\\.|\\[::1\\])' | grep -q ."))
    check("apparmor on", v.sh("cat /sys/module/apparmor/parameters/enabled; grep -q Y /sys/module/apparmor/parameters/enabled"))
    check("firewall", v.sh("nft list table inet orion | grep -q 'policy drop' && systemctl is-active nftables && curl -fsI https://deb.debian.org | head -1"))
    check("broadcom wl driver loads", v.sh("modinfo wl | head -4; modprobe wl && lsmod | grep '^wl '; modprobe -r wl"))
    check("failed units", v.sh("systemctl --failed --no-legend; ! systemctl --failed --no-legend | grep -q ."))
    v.shot("clean"); v.keys("meta_l"); time.sleep(1.5); v.shot("start"); v.type("calc"); time.sleep(1); v.shot("search"); v.keys("ret"); time.sleep(3); v.shot("calculator")
    check("calculator opened", v.user("/usr/lib/orion/orion-ipc state | grep -q orion-calculator"))
    v.user("pkill -f orion-app"); v.move(683, 730); time.sleep(0.8); v.shot("dock-hover"); v.move(683, 300)
    for p in ("control", "calendar", "system", "power"): v.user(f"/usr/lib/orion/orion-ipc panel {p}"); time.sleep(1.2); v.shot(p); v.keys("esc"); time.sleep(0.5)
    for a in ("files", "settings", "store", "notes", "monitor", "photos", "clock", "paint"):
        v.user(f"setsid orion-app {a} >/tmp/app-{a}.log 2>&1 &"); time.sleep(6 if a == "store" else 3.5); v.shot("app-" + a); c, t = v.user(f"cat /tmp/app-{a}.log; pgrep -f 'orion-app {a}' >/dev/null"); log(("PASS " if c == 0 else "FAIL ") + "app " + a, t.strip()[-600:]); v.user(f"pkill -f 'orion-app {a}'"); time.sleep(0.5)
    check("title bars load", v.user("grep -iE 'orion-deco|plugin' $XDG_RUNTIME_DIR/wayfire.log | tail -4; ! grep -iE 'orion-deco.*(fail|error|not)|(fail|error).*orion-deco' $XDG_RUNTIME_DIR/wayfire.log")); check("network shown", v.user("nmcli -t -f TYPE,STATE,CONNECTION device; /usr/lib/orion/orion-ipc state")); check("network up", v.sh("nmcli -t -f TYPE,STATE device | grep '^ethernet:connected'"))
    v.user("setsid orion-app files & setsid foot & sleep 4"); v.shot("two-windows"); v.keys("meta_l", "m"); time.sleep(0.15); v.shot("minimise-anim"); time.sleep(1); v.keys("meta_l", "tab"); time.sleep(1); v.shot("overview"); v.keys("esc"); v.user("pkill foot; pkill -f orion-app")
    v.user("notify-send -i orion-store 'Update finished' 'Everything is current.'"); time.sleep(1.2); v.shot("notification")
    v.user("setsid firefox-esr https://example.com >/dev/null 2>&1 &"); time.sleep(14); v.shot("firefox"); v.user("pkill firefox"); time.sleep(1)
    v.keys("alt", "f4"); v.keys("alt", "f4"); time.sleep(1.5); v.shot("alt-f4-empty")   # nothing open: nothing may close
    v.user("/usr/lib/orion/orion-ipc lock"); time.sleep(2); v.keys("spc"); time.sleep(1); v.shot("lock"); v.keys("backspace"); v.type("nope"); v.keys("ret"); time.sleep(5); v.shot("wrong-password")
    v.type("live"); v.keys("ret"); t = time.time()
    for i in (1, 2, 4, 8): time.sleep(i); v.shot(f"unlock-{i}")
    check("lock screen log", v.sh("journalctl -b --no-pager -o short-monotonic | grep -iE 'pam|orion-lock|unix_chkpwd' | tail -8; tail -15 /run/user/1000/orion-shell.log; ps -eo pid,etimes,args | grep -iE 'chkpwd|quickshell' | head"), 30)
    v.stop()

def wifi():
    """Two pretend Wi-Fi cards: one plays the router, the other is the PC's. Joins it by clicking, like a person."""
    v = boot("wifi", 2048, None)
    # The router gets a network world of its own, or Orion would find itself "connected" to it from the start.
    check("pretend router", v.sh("""(apt-get install -yq dnsmasq-base hostapd iw || (apt-get update -q; apt-get install -yq dnsmasq-base hostapd iw)) >/dev/null 2>&1
modprobe mac80211_hwsim radios=2; sleep 2; ip netns add cafe; iw phy "$(cat /sys/class/net/wlan1/phy80211/name)" set netns name cafe
printf 'interface=wlan1\\nssid=Cafe: 5\\nhw_mode=g\\nchannel=6\\nwpa=2\\nwpa_key_mgmt=WPA-PSK\\nrsn_pairwise=CCMP\\nwpa_passphrase=pass word1\\n' >/tmp/ap.conf
ip netns exec cafe sh -c 'ip link set lo up; ip addr add 10.9.9.1/24 dev wlan1; hostapd -B /tmp/ap.conf; dnsmasq --interface=wlan1 --bind-interfaces --dhcp-range=10.9.9.20,10.9.9.90'; sleep 3; nmcli device; ip netns exec cafe iw dev wlan1 info | grep 'type AP'""", 200), 16)
    v.user("/usr/lib/orion/orion-ipc panel control"); time.sleep(1.5); v.shot("panel"); v.click(1110, 84); t = time.time()
    while time.time() - t < 45 and v.user("/usr/lib/orion/orion-ipc state | grep -q 'Cafe: 5'")[0]: time.sleep(1)
    log(f"    listed after {time.time() - t:.0f}s"); time.sleep(1); v.shot("list")
    check("network is listed", v.user("/usr/lib/orion/orion-ipc state >/tmp/st; cat /tmp/st; grep -q 'Cafe: 5' /tmp/st"))
    v.click(1176, 119); time.sleep(1); v.shot("chosen"); v.type("wrongpass1\n"); time.sleep(30); v.shot("wrong-password")
    v.type("pass word1\n"); time.sleep(14); v.shot("joined"); check("joined by clicking", v.sh("nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device; nmcli -t -f DEVICE,STATE,CONNECTION device | grep -q '^wlan0:connected:'"))
    check("shell knows", v.user("/usr/lib/orion/orion-ipc state >/tmp/st; cat /tmp/st; grep -q '\"ssid\":\"Cafe' /tmp/st")); v.stop()

def update():
    v = boot("update", 3072)
    check("orion is a package", v.sh("dpkg-query -W orion-desktop; ls /etc/*/*.orion-new /etc/*.orion-new 2>/dev/null; true"))
    check("looks for updates", v.user("/usr/lib/orion/orion-update check", 90)); updates(v); v.stop()

def windows():
    v = boot("windows")
    t = time.time(); check("windows support set up", v.user("/usr/lib/orion/orion-installer setup windows", 400)); log(f"    took {time.time() - t:.0f}s")
    check("store opens", v.user("/usr/lib/orion/orion-catalog shelf home | head -c 300", 60)); v.user("setsid orion-app store >/dev/null 2>&1 &"); time.sleep(6); v.shot("store"); v.user("pkill -f 'orion-app store'")
    # Two small apps are enough to show that both ways in work: one from the Store, one downloaded installer opened from Downloads.
    t = time.time(); check("7zip.7zip installs from the Store", v.user("/usr/lib/orion/orion-installer winget 7zip.7zip | tail -2", 600)); log(f"    took {time.time() - t:.0f}s")
    v.user("setsid gtk-launch win-7-zip >/dev/null 2>&1 &"); time.sleep(9); v.shot("win-7-zip")
    check("7-Zip window", v.user("/usr/lib/orion/orion-ipc state | grep win-7-zip")); v.user("/usr/lib/orion/orion-wine wineserver -k"); time.sleep(2)
    v.user("mkdir -p Downloads; curl -fsSL -o Downloads/npp-setup.exe https://github.com/notepad-plus-plus/notepad-plus-plus/releases/download/v8.7.1/npp.8.7.1.Installer.x64.exe", 300)
    v.user("setsid orion-open Downloads/npp-setup.exe >/dev/null 2>&1 &"); time.sleep(5); v.shot("exe-installer"); v.user("pkill -f 'orion-app install'")
    # A downloaded installer asks its questions in its own window, as on Windows. Seeing that window is enough here.
    v.user("setsid /usr/lib/orion/orion-installer install Downloads/npp-setup.exe >/tmp/npp.log 2>&1 &"); t0 = time.time()
    while time.time() - t0 < 90 and v.user("/usr/lib/orion/orion-ipc state | grep -qi npp")[0]: time.sleep(2)
    time.sleep(3); v.shot("exe-installer-window"); check("downloaded .exe opens its installer", v.user("/usr/lib/orion/orion-ipc state | grep -i npp"))
    v.user("/usr/lib/orion/orion-wine wineserver -k; pkill -f 'orion-installer install'"); time.sleep(3)
    check("windows sandbox hides home", v.user("echo secret > ~/private.txt; /usr/lib/orion/orion-wine sh -c 'ls -A ~; ! test -e ~/private.txt && ! test -e $XDG_RUNTIME_DIR/bus && ! umount ~ 2>/dev/null && echo x > ~/Downloads/w.txt' && cat ~/Downloads/w.txt"))
    check("no way round the sandbox through other programs", v.user("/usr/lib/orion/orion-wine sh -c 'for p in /proc/[0-9]*; do test -e $p/root$HOME/private.txt && echo found $p; done; true' | tee /tmp/leak; ! grep -q found /tmp/leak"))
    check("links from Windows open the browser", v.user("/usr/lib/orion/orion-wine wine winebrowser https://example.com; sleep 8; pgrep -f firefox | head -1")); v.shot("link"); v.stop()

PSS = "for p in /proc/[0-9]*; do k=$(awk '/^Pss:/{print $2}' $p/smaps_rollup 2>/dev/null); [ -n \"$k\" ] && echo \"$k $(cat $p/comm)\"; done | sort -rn | head -%d; free -m"
BUSY = """nohup python3 -c '
import time
def r(): f = [int(x) for x in open("/proc/stat").readline().split()[1:9]]; return sum(f), f[3] + f[4]
a = r()
while True:
    time.sleep(1); b = r(); open("/tmp/busy", "a").write("%d\\n" % (100 - 100 * (b[1] - a[1]) / max(1, b[0] - a[0]))); a = b
' >/dev/null 2>&1 &"""
def busy(v, label):
    _, t = v.sh("cat /tmp/busy; : > /tmp/busy"); n = [int(x) for x in t.split() if x.isdigit()]
    if n: log(f"    processor while {label}: most {max(n)}%, average {sum(n) // len(n)}%, {sum(x >= 98 for x in n)} of {len(n)} seconds full")

def looks():
    """How Windows apps look on the desktop, what is running when nothing is, and whether closed apps really leave."""
    v = boot("looks"); time.sleep(10)
    check("earlyoom runs with our settings", v.sh("systemctl restart earlyoom; sleep 1; tr '\\0' ' ' </proc/$(pidof earlyoom)/cmdline | tee /tmp/eo; grep -q -- '-m 5' /tmp/eo"))
    check("idle, by program", v.sh(PSS % 22), 30)
    for label, env in (("as shipped", ""),):
        v.user("pkill -f '[o]rion/orion-shell'; pkill -x quickshell; sleep 1; %s setsid /usr/lib/orion/orion-shell >/dev/null 2>&1 &" % env); time.sleep(14)
        check("shell " + label, v.sh("p=$(pgrep -u orion -x quickshell | head -1); grep -E '^(Pss|Pss_Anon)' /proc/$p/smaps_rollup; awk '/^[0-9a-f]+-/{n=$6?$6:\"memory\"; a=$1} /^Size:/{z=$2} /^Private_Dirty:/{if($2>3000) print $2, z, n}' /proc/$p/smaps | sort -rn | head -14; ls /proc/$p/task | wc -l; free -m | sed -n 2p"), 22)
    check("shares", v.sh("cat /sys/fs/cgroup/user.slice/user-1000.slice/user@1000.service/cgroup.controllers; cat /sys/fs/cgroup/user.slice/user-1000.slice/user@1000.service/app.slice/cpu.max /sys/fs/cgroup/user.slice/user-1000.slice/session-*.scope/cpu.weight /sys/fs/cgroup/user.slice/cpu.weight"))
    v.sh(BUSY); v.sh("nohup sh -c 'while sleep 2; do echo $(cut -d. -f1 /proc/uptime) $(awk \"/MemAvailable|SwapFree/{print \\$2}\" /proc/meminfo) $(ps -eo rss,comm --sort=-rss | sed -n 2,4p | tr \"\\n\" \" \"); done' >/tmp/memory 2>/dev/null &")
    t = time.time(); check("windows support set up", v.user("/usr/lib/orion/orion-installer setup windows", 400)); busy(v, "setting up Windows apps")
    check("look is set", v.user("cat .local/share/orion/windows/orion-look; echo; fc-list | grep -i 'orion ui'; grep -iE 'ActiveBorder|MS Shell' .local/share/orion/windows/*.reg"))
    for ident, slug, wait in (("7zip.7zip", "win-7-zip", 8), ("Notepad++.Notepad++", "win-notepad", 10), ("Discord.Discord", "win-discord", 60), ("Anthropic.Claude", "win-claude", 45), ("Telegram.TelegramDesktop", "win-telegram", 14), ("Google.Chrome", "win-google-chrome", 20)):
        check(f"{ident} installs", v.user(f"/usr/lib/orion/orion-installer winget {ident} | tail -2; ls .local/share/applications | grep win- | tr '\n' ' '", 600)); busy(v, "installing it")
        v.user(f"setsid gtk-launch $(basename $(ls .local/share/applications/{slug}*.desktop | head -1) .desktop) >/dev/null 2>&1 &"); time.sleep(3); v.shot(slug + "-starting"); time.sleep(wait); v.shot(slug); busy(v, "starting it")
        check("its window", v.user("/usr/lib/orion/orion-ipc state")); check("where it runs", v.sh("for p in $(pgrep -u orion -f '[.]exe' | head -3); do cat /proc/$p/comm /proc/$p/cgroup; done; free -m | sed -n 2p"), 8)
        time.sleep(15); busy(v, "it is open"); check("memory of the app", v.sh("free -m | sed -n 2,3p; ls -la /home/orion/.local/share/orion/windows/orion-shared | awk '{s+=$5; n++} END{print n-4, s/1e6}'; for p in $(pgrep -u orion 'Cr|exe|Util|chrome'); do awk -v n=\"$(cat /proc/$p/comm)\" '/^Pss:/{s=$2} /^Private_Dirty/{d=$2} END{print s, d, n}' /proc/$p/smaps_rollup; done | sort -rn | awk '{a+=$1; b+=$2; if (NR<9) print} END{print NR, a/1024, b/1024}'"), 14)
        if slug == "win-7-zip": v.click(1000, 400); v.keys("alt", "f"); time.sleep(1); v.shot(slug + "-menu"); v.keys("esc"); v.keys("esc"); v.keys("alt", "t"); time.sleep(0.4); v.keys("o"); time.sleep(2); v.shot(slug + "-options"); v.keys("esc")
        if slug == "win-google-chrome": v.click(700, 400); v.keys("ret"); time.sleep(12); v.shot(slug + "-on"); check("memory by the second", v.sh("tail -28 /tmp/memory; journalctl -b --no-pager -o short-monotonic | grep -iE 'oom|earlyoom|killed' | tail -8"), 36)
        v.keys("meta_l", "shift", "m"); time.sleep(2); v.shot(slug + "-big"); v.keys("meta_l", "shift", "m"); time.sleep(1.5); v.shot(slug + "-again")
        if slug in ("win-7-zip", "win-notepad"): v.keys("alt", "f4"); time.sleep(2)
        elif slug != "win-discord": v.user("/usr/lib/orion/orion-wine wineserver -k"); time.sleep(3)
        else:
            v.keys("alt", "f4"); time.sleep(4); check("closed Discord", v.user("/usr/lib/orion/orion-ipc state; pgrep -ic discord.exe; true")); v.shot("closed")
            v.user("pkill firefox"); check("and it is gone after a while", v.user("for i in $(seq 100); do pgrep -i discord.exe >/dev/null || break; sleep 3; done; ! pgrep -il discord.exe; pgrep -fl 'exe' | head; /usr/lib/orion/orion-idle; true", 330)); check("memory back", v.sh("free -m"))
    v.user("setsid foot >/dev/null 2>&1 &"); time.sleep(3); v.shot("terminal")
    check("shell log", v.user("tail -20 $XDG_RUNTIME_DIR/orion-shell.log; grep -iE 'error|not found|EE ' $XDG_RUNTIME_DIR/wayfire.log | head -20; true"), 40); check("idle again, by program", v.sh(PSS % 22), 30); v.stop()

def edges():
    """Opens the apps that draw their own title bar again and again, and follows their windows from second to second."""
    v = boot("edges"); time.sleep(8)
    for f in ("xtree", "xgrab"): v.sh(f"cat >/tmp/{f}.py <<'EOF'\n" + (pathlib.Path(__file__).parent / f"{f}.py").read_text() + "\nEOF\ntouch /run/orion-deco-log")
    check("windows support set up", v.user("/usr/lib/orion/orion-installer setup windows", 400))
    look = r"""python3 /tmp/xtree.py | grep ^shown; /usr/lib/orion/orion-ipc state | grep -o '"windows":[^]]*'"""
    def grab(n, who):
        c, t = v.user(f"rm -f /tmp/g.png; python3 /tmp/xgrab.py {who} /tmp/g.png && base64 -w0 /tmp/g.png", 40); last = t.strip().splitlines()[-1:] or [""]
        try: v.n += 1; (out / f"{v.name}-{v.n:02d}-{n}-DRAWN.png").write_bytes(base64.b64decode(last[0], validate=True))
        except Exception as e: log("    no grab", t[-200:], e)
    for ident, slug, wait, extra in (("Telegram.TelegramDesktop", "win-telegram", 14, ""), ("Spotify.Spotify", "win-spotify", 45, ""), ("Discord.Discord", "win-discord", 60, ""), ("Microsoft.VisualStudioCode", "win-visual-studio-code", 40, ""), ("Google.Chrome", "win-google-chrome", 22, "")):
        if ident: check(f"{ident} installs", v.user(f"/usr/lib/orion/orion-installer winget {ident} | tail -1", 600))
        n = slug[4:].strip("*") + ("-inproc" if extra else ""); who = {"win-google-chrome": "chrome", "win-claude": "claude", "win-telegram": "telegram"}.get(slug, "")
        c, t = v.user(f"f=$(ls .local/share/applications/{slug}*.desktop | head -1); e=$(sed -n 's/^Exec=//p' $f | head -1 | sed 's/ %[a-zA-Z]//g'); echo \"$e\"; eval \"setsid $e {extra} >/dev/null 2>&1 &\""); log(f"  {n}: {t.strip()[:200]}"); time.sleep(wait); v.shot(n)
        if slug == "win-discord": v.user("pkill firefox"); time.sleep(2)
        check("free part of the screen", v.user("cat $XDG_RUNTIME_DIR/orion-workarea; ls -l /usr/lib/orion/orion-xarea"))
        check("memory", v.sh("free -m | sed -n 2p; pgrep -u orion -cf '[.]exe'"))
        for label in ("big", "again", "big2", "again2"):
            v.sh(f"echo == {n} {label} >>/run/user/1000/wayfire.log"); v.keys("meta_l", "shift", "m"); t = time.time()
            for at in (0.5, 3): time.sleep(max(0, t + at - time.time())); v.shot(f"{n}-{label}-{at}")
            if who and label == "again": grab(f"{n}-{label}", who)
            log(f"  {n} {label}: " + v.user(look)[1].strip().replace("\n", " ; ")[:300])
            if label == "again": v.move(700, 300); v.move(720, 320); time.sleep(1); v.shot(f"{n}-{label}-moved")
        v.user("/usr/lib/orion/orion-wine wineserver -k; pkill firefox"); time.sleep(4)
    v.stop()

def android():
    v = boot("android")
    check("binder", v.sh("modprobe binder_linux; ls /dev/*binder; grep binder /proc/filesystems; test -e /dev/vndbinder || grep -q binder /proc/filesystems"))
    t = time.time(); check("android image download", v.sh("set -o pipefail; /usr/lib/orion/orion-admin android-setup 2>&1 | tr '\\r' '\\n' | tail -4; sed -n '/properties/,$p' /var/lib/waydroid/waydroid.cfg", 900), 20); log(f"    took {time.time() - t:.0f}s")
    t = time.time(); check("android .apk installed", v.user("p=org.fossify.calendar; c=$(curl -fsS https://f-droid.org/api/v1/packages/$p | python3 -c 'import json,sys; print(json.load(sys.stdin)[\"suggestedVersionCode\"])'); /usr/lib/orion/orion-installer fetch https://f-droid.org/repo/${p}_$c.apk $p.apk | tail -4; waydroid app list | grep -q $p", 700)); log(f"    took {time.time() - t:.0f}s"); v.shot("installed")
    check("waydroid", v.sh("waydroid status; tail -25 /var/lib/waydroid/waydroid.log; systemctl is-active waydroid-container"), 40)
    v.user("setsid /usr/lib/orion/orion-android launch org.fossify.calendar >/tmp/al.log 2>&1 &")
    for i, s in enumerate((4, 8, 15)): time.sleep(s); v.shot(f"app{i}")
    check("android app has its own window", v.user("cat /tmp/al.log; /usr/lib/orion/orion-ipc state; /usr/lib/orion/orion-ipc state | grep waydroid.org.fossify.calendar"))
    why = "for p in persist.waydroid.multi_windows waydroid.active_apps ro.hardware.egl ro.hardware.gralloc sys.boot_completed sys.user.0.ce_available dev.bootcomplete waydroid.open_windows; do echo $p=$(waydroid prop get $p 2>&1 | tail -1); done"
    check("android settings", v.user(why), 12)
    look = "waydroid shell -- sh -c 'dumpsys activity activities | grep -E \"ResumedActivity|topResumed|Hist\" | head; dumpsys window displays | grep -E \"init=|mCurrentFocus|mFocusedApp\" | head -6'; waydroid shell -- logcat -d -t 1500 | grep -iE 'ActivityTaskManager|hwcomposer|swiftshader|gralloc|EGL|Displayed|ANR' | cut -c1-230 | tail -45"
    check("what android shows", v.sh(look, 60), 60)
    v.user("setsid /usr/lib/orion/orion-android launch org.fossify.calendar >>/tmp/al.log 2>&1 &"); time.sleep(8); v.shot("second"); check("after a second start", v.user("cat /tmp/al.log; /usr/lib/orion/orion-ipc state")); check("what android shows now", v.sh(look, 60), 60)
    v.user("/usr/lib/orion/orion-ipc start"); time.sleep(1.5); v.shot("start"); v.keys("esc"); v.user("/usr/lib/orion/orion-wine true")
    for i in range(2):   # closing and opening again is what people do all day
        v.keys("alt", "f4"); time.sleep(3); v.user("setsid /usr/lib/orion/orion-android launch org.fossify.calendar >/dev/null 2>&1 &"); t = time.time()
        while time.time() - t < 40 and v.user("/usr/lib/orion/orion-ipc state | grep waydroid.org.fossify.calendar")[0]: time.sleep(0.2)
        log(f"    opened again in {time.time() - t:.1f}s")
    v.shot("again"); time.sleep(3); v.shot("again-settled"); check("android log", v.sh("waydroid logcat -d 2>/dev/null | grep -iE 'fatal|crash' | tail -8; true")); check("memory with Android open", v.sh("free -m"))
    for _ in range(3): v.keys("alt", "f4"); time.sleep(1.5)   # nothing of Android is open now, so it should leave by itself
    t = time.time()
    while time.time() - t < 200 and v.user("waydroid status | grep -q 'Session:.*RUNNING'")[0] == 0: time.sleep(5)
    log(f"    Android left after {time.time() - t:.0f}s"); check("Android stops when no app of it is open", v.user("waydroid status; ! waydroid status | grep -q 'Session:.*RUNNING'")); time.sleep(5); check("memory after that", v.sh("free -m")); v.shot("rested")
    v.user("setsid /usr/lib/orion/orion-android launch org.fossify.calendar >/tmp/al.log 2>&1 &"); t = time.time()
    while time.time() - t < 120 and v.user("/usr/lib/orion/orion-ipc state | grep waydroid.org.fossify.calendar")[0]: time.sleep(0.5)
    log(f"    opened from nothing in {time.time() - t:.0f}s"); check("an app starts Android again", v.user("/usr/lib/orion/orion-ipc state | grep waydroid.org.fossify.calendar")); time.sleep(3); v.shot("from-rest"); v.stop()

def linux():
    v = boot("linux")
    check("flatpak from Flathub", v.user("set -o pipefail; /usr/lib/orion/orion-installer flathub org.gnome.clocks Clocks | tail -3; flatpak list --user --app", 600)); v.user("setsid flatpak run org.gnome.clocks >/dev/null 2>&1 &"); time.sleep(10); v.shot("flatpak")
    check("installed list", v.user("/usr/lib/orion/orion-installer apps"), 4); v.stop()

OVMF = ["-drive", "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd"]
def install():
    """Installs Orion to an empty disk the way a person would, then starts the PC from that disk."""
    disk, nv = "/tmp/target.img", "/tmp/vars.fd"; subprocess.run(["truncate", "-s", "30G", disk], check=True); subprocess.run(["cp", "/usr/share/OVMF/OVMF_VARS_4M.fd", nv], check=True)
    fw = [*OVMF, "-drive", f"if=pflash,format=raw,file={nv}"]
    # A root shell on the serial port, handed in by the "firmware": the same disc and disk a person would use, nothing changed on them.
    unit = "[Unit]\nDefaultDependencies=no\n[Service]\nEnvironment=TERM=dumb\nExecStart=/bin/bash\nRestart=always\nRestartSec=0\nStandardInput=tty\nTTYPath=/dev/ttyS0\nTTYReset=yes\nKillMode=process\nIgnoreSIGPIPE=no\nSendSIGHUP=yes\n"
    for n, body in (("systemd.extra-unit.orion-test.service", unit), ("systemd.unit-dropin.sysinit.target", "[Unit]\nWants=orion-test.service\n")):
        fw += ["-smbios", f"type=11,value=io.systemd.credential.binary:{n}={base64.b64encode(body.encode()).decode()}"]
    target = ["-drive", f"file={disk},format=raw,if=virtio,cache=unsafe"]
    v = boot("install", 4096, None, [*fw, *target], direct=False); check("uefi", v.sh("test -d /sys/firmware/efi && lsblk"))
    v.user("setsid orion-install-os >/tmp/cal.log 2>&1 &"); time.sleep(10); v.shot("welcome")
    for step in ("locale", "keyboard", "partition"): v.keys("alt", "n"); time.sleep(5); v.shot(step)
    v.click(500, 166); time.sleep(2); v.shot("erase"); v.keys("alt", "n"); time.sleep(4); v.shot("users")
    v.type("Sam\t"); time.sleep(0.5); v.type("\t\torion123\torion123"); time.sleep(1.5); v.shot("users-filled")
    v.keys("alt", "n"); time.sleep(3); v.shot("android-choice")
    v.keys("alt", "n"); time.sleep(4); v.shot("summary"); v.keys("alt", "i"); time.sleep(3); v.shot("confirm"); v.keys("alt", "i"); t = time.time()
    for i in range(60):
        time.sleep(10)
        if i % 6 == 2: v.shot(f"installing{i}")
        if i == 3 and v.sh("grep -q 'Starting job' /root/.cache/calamares/session.log")[0]: log("FAIL the installation never began"); check("installer log", v.sh("tail -25 /root/.cache/calamares/session.log"), 25); v.stop(); return
        if v.sh("grep -q 'ViewManager::onInstallationFailed\\|Installation failed\\|Setup failed' /root/.cache/calamares/session.log")[0] == 0: log("FAIL the installer reported an error"); check("what it left", v.sh("ls -la /tmp/calamares-root*/boot; tail -60 /root/.cache/calamares/session.log"), 75); v.shot("failed"); v.stop(); return
        if v.sh("grep -q '( 30 / 30 )' /root/.cache/calamares/session.log; a=$?; mount | grep -q /tmp/calamares; b=$?; test $a = 0 -a $b = 1")[0] == 0: log(f"    installed in {time.time() - t:.0f}s"); break
    v.shot("finished"); check("installer log", v.sh("grep -iE 'error|fail|warn|Starting job' /root/.cache/calamares/session.log | tail -45; lsblk -f"), 60); v.stop()
    v = VM([*fw, *target], "installed", 4096)
    for i, s in enumerate((5, 5, 8, 12, 15)): time.sleep(s); v.shot(f"boot{i}")
    check("installed system", (0 if v.ready() else 1, "")); check("what is installed", v.sh("cat /etc/os-release | head -3; lsblk -f; df -h /; getent passwd 1000; cat /etc/hostname /etc/default/locale; systemctl is-active greetd; systemctl --failed --no-legend; systemd-analyze; dpkg-query -W orion-desktop; ls /boot/efi/EFI; swapon --show"), 45)
    check("sign-in screen log", v.sh("cat /run/orion-greeter/log | tail -20; journalctl -b --no-pager -u greetd -o cat | tail -12"), 34)
    v.keys("spc"); time.sleep(1); v.keys("backspace"); v.type("orion123\n"); time.sleep(14); v.shot("desktop"); time.sleep(10); v.shot("later")
    check("Android left out, as chosen by default, and the desktop kept", v.sh("! dpkg -s waydroid >/dev/null 2>&1 && dpkg-query -W orion-desktop quickshell wayfire"))
    check("signed in as the new person", v.sh("pgrep -u 1000 -x quickshell && ! ls -d /run/live 2>/dev/null; loginctl list-sessions --no-legend; journalctl -b -p 3 --no-pager -o cat | tail -15; free -m; pgrep -u 1000 -x quickshell"), 26); v.stop()

def updates(v):
    """Publish a newer Orion on this machine, update to it, then go back. Files in the home folder must survive."""
    www = pathlib.Path("/tmp/www"); subprocess.run(["rm", "-rf", str(www), "/tmp/newer"]); www.mkdir()
    deb = next(build.glob("orion-desktop_*.deb")); subprocess.run(["dpkg-deb", "-R", str(deb), "/tmp/newer"], check=True)
    c = pathlib.Path("/tmp/newer/DEBIAN/control"); old = re.search(r"^Version: (.+)$", c.read_text(), re.M)[1]; new = old + ".1"
    c.write_text(c.read_text().replace(f"Version: {old}", f"Version: {new}")); pathlib.Path("/tmp/newer/usr/share/orion/version").write_text(new + "\n"); pathlib.Path("/tmp/newer/usr/share/orion/added-by-update").write_text("yes\n")
    name = f"orion-desktop_{new}_amd64.deb"; subprocess.run(["dpkg-deb", "--root-owner-group", "-Zxz", "-b", "/tmp/newer", str(www / name)], check=True, stdout=subprocess.DEVNULL)
    import hashlib; b = (www / name).read_bytes(); (www / "update.json").write_text(json.dumps({"version": new, "deb": name, "sha256": hashlib.sha256(b).hexdigest(), "size": len(b), "notes": "Test"}))
    (www / "release.json").write_text(json.dumps({"assets": [{"name": n, "browser_download_url": f"http://10.0.2.2:8099/{n}"} for n in ("update.json", name)]}))
    srv = subprocess.Popen(["python3", "-m", "http.server", "8099", "-d", str(www)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        v.user("mkdir -p Documents; echo my-work > Documents/keep.txt; echo '{\"dark\": false}' > .config/orion/settings.json; sha256sum Documents/keep.txt .config/orion/settings.json > /tmp/before")
        v.sh("echo '# my own change' >> /etc/nftables.conf; sed -e 's#\"https://\"#\"http://\"#g' -e 's#/run/live/medium#/run/none#' /usr/lib/orion/orion-admin > /tmp/oa; echo http://10.0.2.2:8099/release.json > /usr/share/orion/update-source")
        t = time.time(); r = v.sh("python3 -I /tmp/oa update > /tmp/up.txt 2>&1; c=$?; grep -vE '^(dl|pm)status' /tmp/up.txt | grep -E '^(@|E:|W:|dpkg|Err)' | tail -15; exit $c", 900); ok = check("update installs", r, 16); log(f"    took {time.time() - t:.0f}s")
        ok &= check("new version in place", v.sh(f"dpkg-query -W orion-desktop; grep -qx '{new}' /usr/share/orion/version && test -e /usr/share/orion/added-by-update && grep -q '@restart' /tmp/up.txt"))
        ok &= check("home files untouched", v.user("sha256sum -c /tmp/before")); ok &= check("own changes in /etc kept", v.sh("grep -q 'my own change' /etc/nftables.conf"))
        ok &= check("desktop still running", v.user("/usr/lib/orion/orion-ipc state"), 2); v.shot("after-update")
        ok &= check("trial session refuses", v.sh("/usr/lib/orion/orion-admin update; test $? -ne 0"))
        ok &= check("tampered update refused", v.sh("true")) and tampered(v, www, new)
        ok &= check("go back works", v.sh(f"python3 -I /tmp/oa orion-back 2>&1 | grep -E '^(@|E:)'; dpkg-query -W -f '${{Version}}' orion-desktop | grep -qx '{old}' && ! test -e /usr/share/orion/added-by-update", 200))
        if ok: (out / "update-ok").write_text("yes\n")
    finally: srv.terminate()

def tampered(v, www, new):
    m = json.loads((www / "update.json").read_text()); good = m["version"]; m["version"] = new + ".9"; m["sha256"] = "0" * 64; (www / "update.json").write_text(json.dumps(m))
    v.sh("echo http://10.0.2.2:8099/release.json > /usr/share/orion/update-source"); return check("damaged download refused", v.sh(f"python3 -I /tmp/oa update 2>&1 | grep -E '^E:' | grep damaged; dpkg-query -W -f '${{Version}}' orion-desktop | grep -qx '{new}'", 400))

def cpu():
    """Do the coding tools start on a 2012 Intel processor (no AVX2)? An unsupported instruction would stop them here."""
    sh = lambda c, t=400: (lambda r: (r.returncode, (r.stdout + r.stderr).decode("utf-8", "replace")))(subprocess.run(["bash", "-c", c], capture_output=True, timeout=t))
    check("control: emulation works", sh("qemu-x86_64 -cpu IvyBridge /usr/bin/true"))
    check("Claude Code on Ivy Bridge", sh("cd /tmp; b=https://downloads.claude.ai/claude-code-releases; v=$(curl -fsS $b/latest); curl -fsSL -o claude $b/$v/linux-x64/claude && chmod +x claude && HOME=/tmp/h timeout 240 qemu-x86_64 -cpu IvyBridge ./claude --version 2>&1 | tail -5; exit ${PIPESTATUS[0]}"))
    check("Codex on Ivy Bridge", sh("cd /tmp; r=https://registry.npmjs.org/@openai/codex; v=$(curl -fsS $r/latest | python3 -c 'import json,sys; print(json.load(sys.stdin)[\"version\"])'); mkdir -p cx; curl -fsSL $(curl -fsS $r/$v-linux-x64 | python3 -c 'import json,sys; print(json.load(sys.stdin)[\"dist\"][\"tarball\"])') | tar -xz -C cx; e=$(find cx -type f -name codex | head -1); echo $e; chmod +x $e; HOME=/tmp/h timeout 240 qemu-x86_64 -cpu IvyBridge $e --version 2>&1 | tail -5; exit ${PIPESTATUS[0]}"))

def firmware(kind):
    iso = next(build.glob("*.iso")); extra = OVMF if kind == "uefi" else []
    v = VM(["-cdrom", str(iso), "-boot", "d", *extra], kind)
    for at in (6, 4, 8, 12, 30): time.sleep(at); v.shot("t")
    v.stop()
if __name__ == "__main__":
    for step in sys.argv[1:]:
        log("=====", step)
        try: {"live": live, "smoke": live, "update": update, "wifi": wifi, "windows": windows, "looks": looks, "edges": edges, "android": android, "linux": linux, "install": install, "cpu": cpu}.get(step, lambda: firmware(step))()
        except Exception as e:
            import traceback; log("HARNESS ERROR", traceback.format_exc())
