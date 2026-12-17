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
        for s in ("qmp", "ser"): pathlib.Path(f"/tmp/{s}").unlink(missing_ok=True)
        base = ["qemu-system-x86_64", "-enable-kvm", "-cpu", "host", "-smp", "2", "-m", str(mem), "-vga", "none", "-device", "virtio-vga,xres=1366,yres=768", "-display", "none", "-device", "qemu-xhci", "-device", "usb-tablet", "-device", "usb-kbd",
                "-nic", "user,model=virtio-net-pci", "-audiodev", "none,id=a", "-device", "intel-hda", "-device", "hda-duplex,audiodev=a", "-qmp", "unix:/tmp/qmp,server,nowait", "-serial", "unix:/tmp/ser,server,nowait"]
        self.p = subprocess.Popen(base + args, stderr=open(out / f"{name}-qemu.txt", "wb")); self.t = time.time(); time.sleep(1.5)
        self.q = socket.socket(socket.AF_UNIX); self.q.connect("/tmp/qmp"); self.qf = self.q.makefile("rw"); self.qf.readline(); self.qmp("qmp_capabilities")
        self.s = socket.socket(socket.AF_UNIX); self.s.connect("/tmp/ser"); self.buf = b""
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
        m = {" ": "spc", ".": "dot", "-": "minus", "/": "slash", "*": ("shift", "8"), "+": ("shift", "equal")}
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
    USER = 'u=${U:-orion}; i=$(id -u $u); e=$(tr "\\0" "\\n" </proc/$(pgrep -u $u -x quickshell | head -1)/environ | grep -E "^(WAYLAND_DISPLAY|DISPLAY|XDG_[A-Z_]+|DBUS_SESSION_BUS_ADDRESS|QT_[A-Z_]+|XCURSOR_[A-Z]+)="); cd /home/$u; exec runuser -u $u -- env HOME=/home/$u USER=$u PATH=/usr/local/bin:/usr/bin:/bin $e bash -c "$C"'
    def user(self, cmd, timeout=60): return self.sh("C=" + "'" + cmd.replace("'", "'\\''") + "'\n" + self.USER, timeout)
    def stop(self):
        try: self.qmp("quit")
        except Exception: pass
        try: self.p.wait(10)
        except Exception: self.p.kill()
    def ready(self, timeout=240):
        end = time.time() + timeout
        while time.time() < end:
            self.s.sendall(b"\n"); time.sleep(1); self.buf = b""; self.s.sendall(b"echo up$((40+2))\n")
            if self.read(b"up42", 3): self.s.sendall(b"stty -echo cols 400; PS1=; PS2=\n"); time.sleep(0.3); return True
        return False

APPEND = "boot=live components quiet splash loglevel=3 systemd.show_status=false vt.global_cursor_default=0 username=orion user-fullname=Orion hostname=orion plymouth.ignore-serial-consoles systemd.debug_shell=ttyS0"
def check(label, res, show=12):
    c, t = res; log(("PASS " if c == 0 else "FAIL ") + label); [log("    " + l[:260]) for l in t.strip().splitlines()[-show:]]; return c == 0

def live():
    iso = next(build.glob("*.iso")); v = VM(["-kernel", str(build / "vmlinuz"), "-initrd", str(build / "initrd"), "-append", APPEND, "-cdrom", str(iso)], "live")
    for i in range(7): time.sleep(1.6); v.shot(f"boot{i}")
    log("serial shell:", v.ready())
    ov = build / "overlay.tar.gz"
    if os.environ.get("APPLY_OVERLAY") == "1":
        srv = subprocess.Popen(["python3", "-m", "http.server", "8099", "-d", str(build)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        check("overlay applied", v.sh("until curl -fs http://10.0.2.2:8099/overlay.tar.gz -o /tmp/o.tgz; do sleep 1; done; systemctl stop greetd; tar -C / -xzf /tmp/o.tgz; chmod 755 /usr/lib/orion/* /usr/bin/orion-*; systemctl daemon-reload; /usr/lib/orion/orion-live; rm -f /run/greetd.run; systemctl start greetd", 120)); srv.terminate()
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
    check("boot time", v.sh("systemd-analyze; systemd-analyze blame | head -12"), 14)
    check("shell answers", v.user("/usr/lib/orion/orion-ipc state"))
    check("shell log", v.user("tail -40 $XDG_RUNTIME_DIR/orion-shell.log"), 40)
    check("wayfire log", v.user("grep -iE 'error|fail|could not|EE ' $XDG_RUNTIME_DIR/wayfire.log | head -20; true"), 20)
    time.sleep(8); check("idle memory", v.sh("pkill -f 'orion-app welcome'; sleep 4; free -m; ps -eo rss,comm --sort=-rss | head -14"), 20)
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
    v.user("setsid orion-app files & setsid foot & sleep 4"); v.shot("two-windows"); v.keys("meta_l", "m"); time.sleep(0.15); v.shot("minimise-anim"); time.sleep(1); v.keys("meta_l", "tab"); time.sleep(1); v.shot("overview"); v.keys("esc"); v.user("pkill foot; pkill -f orion-app")
    v.user("notify-send -i orion-store 'Update finished' 'Everything is current.'"); time.sleep(1.2); v.shot("notification")
    v.user("setsid firefox-esr https://example.com >/dev/null 2>&1 &"); time.sleep(14); v.shot("firefox"); v.user("pkill firefox"); time.sleep(1)
    v.user("/usr/lib/orion/orion-ipc lock"); time.sleep(2); v.keys("spc"); time.sleep(1); v.shot("lock"); v.keys("backspace"); v.type("live"); v.keys("ret"); time.sleep(3); v.shot("unlocked")
    apps(v); v.stop()

def apps(v):
    log("== Windows apps")
    check("wine", v.user("wine --version", 60))
    t = time.time(); check("windows support set up", v.user("/usr/lib/orion/orion-installer setup windows", 400)); log(f"    took {time.time() - t:.0f}s")
    v.user("mkdir -p Downloads; cd Downloads; curl -fsSL -o 7z-x64.exe https://www.7-zip.org/a/7z2409-x64.exe; curl -fsSL -o DiscordSetup.exe 'https://discord.com/api/downloads/distributions/app/installers/latest?channel=stable&platform=win&arch=x64'; ls -la", 300)
    v.user("setsid orion-open Downloads/DiscordSetup.exe >/dev/null 2>&1 &"); time.sleep(5); v.shot("discord-installer"); v.user("pkill -f 'orion-app install'")
    v.user("setsid sh -c '/usr/lib/orion/orion-installer install Downloads/DiscordSetup.exe' >/tmp/discord.jsonl 2>&1 &")
    for i in range(16):
        time.sleep(12)
        if i % 3 == 1: v.shot(f"discord-{i}")
        if v.sh("grep -qE '\"(done|error)\"' /tmp/discord.jsonl")[0] == 0: break
    check("discord .exe installed", v.user("cat /tmp/discord.jsonl; grep -q '\"done\"' /tmp/discord.jsonl && ls .local/share/applications && cat .local/share/applications/win-discord.desktop"), 24); time.sleep(40); v.shot("discord-running")
    check("discord process", v.user("pgrep -af -i discord | cut -c1-160 | head; pgrep -i discord >/dev/null; tail -5 .local/share/orion/windows-install.log")); check("windows sandbox hides home", v.user("echo secret > ~/private.txt; /usr/lib/orion/orion-wine sh -c 'ls -A ~; ! test -e ~/private.txt && ! test -e $XDG_RUNTIME_DIR/bus && echo x > ~/Downloads/w.txt' && cat ~/Downloads/w.txt")); v.user("/usr/lib/orion/orion-wine wineserver -k"); time.sleep(2); v.shot("after-discord")
    log("== Android apps")
    check("binder", v.sh("modprobe binder_linux; ls -la /dev/binder* /dev/*binder; grep binder /proc/filesystems; test -e /dev/vndbinder || grep -q binder /proc/filesystems"))
    t = time.time(); check("android image download", v.sh("set -o pipefail; /usr/lib/orion/orion-admin android-setup 2>&1 | tail -4", 900)); log(f"    took {time.time() - t:.0f}s")
    v.user("cd Downloads; curl -fsSL -o clock.apk https://f-droid.org/repo/org.fossify.calendar_25.apk; ls -la clock.apk", 120)
    check("android .apk installed", v.user("/usr/lib/orion/orion-installer install Downloads/clock.apk", 400)); v.shot("android-installed")
    v.user("setsid waydroid app launch org.fossify.calendar >/dev/null 2>&1 &"); time.sleep(25); v.shot("android-app")
    log("== Linux apps")
    check("flatpak from Flathub", v.user("/usr/lib/orion/orion-installer flathub org.gnome.clocks Clocks | tail -3", 600)); check("free space", v.sh("df -h /; free -m"))

def firmware(kind):
    iso = next(build.glob("*.iso")); extra = ["-drive", "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd"] if kind == "uefi" else []
    v = VM(["-cdrom", str(iso), "-boot", "d", *extra], kind)
    for at in (6, 4, 8, 12, 30): time.sleep(at); v.shot("t")
    v.stop()
if __name__ == "__main__":
    for step in sys.argv[1:]:
        log("=====", step)
        try: live() if step == "live" else firmware(step)
        except Exception as e:
            import traceback; log("HARNESS ERROR", traceback.format_exc())
