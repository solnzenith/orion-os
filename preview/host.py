"""Runs Orion QML on Windows or Linux without a compositor and saves a screenshot.
   host.py <file.qml> <out.png> [--size WxH] [--eval JS] [--wait ms] [--light] [-- app args]"""
import json, os, pathlib, subprocess, sys, time, datetime, mimetypes
from PySide6.QtCore import QObject, Property, QSize, Qt, QTimer, QUrl, Signal, Slot
from PySide6.QtGui import QGuiApplication, QIcon, QPixmap
from PySide6.QtQml import QJSValue, QQmlApplicationEngine, qmlRegisterSingletonInstance, QQmlExpression, QQmlProperty
from PySide6.QtQuick import QQuickImageProvider, QQuickWindow

ROOT = pathlib.Path(__file__).resolve().parent.parent
argv = sys.argv[1:]
extra = argv[argv.index("--") + 1:] if "--" in argv else []
if "--" in argv: argv = argv[:argv.index("--")]
def opt(name, default=None):
    return argv[argv.index(name) + 1] if name in argv else default
MOCK = json.loads((ROOT / "preview/mock.json").read_text(encoding="utf-8"))

class Sys(QObject):
    settingsChanged = Signal()
    def __init__(self):
        super().__init__(); self._s = json.loads((ROOT / "system/usr/share/orion/defaults.json").read_text(encoding="utf-8"))
        self._s["wallpaper"] = str(ROOT / "system/usr/share/orion/wallpapers/belt.jpg")
        if "--light" in argv: self._s["dark"] = False; self._s["wallpaper"] = str(ROOT / "system/usr/share/orion/wallpapers/dawn.jpg")
    settings = Property("QVariantMap", lambda s: s._s, notify=settingsChanged)
    home = Property(str, lambda s: "/home/sam", constant=True)
    user = Property(str, lambda s: "sam", constant=True)
    args = Property("QStringList", lambda s: extra, constant=True)
    preview = Property(bool, lambda s: True, constant=True)
    def js(self, f, *a):
        if f.isCallable():
            r = f.call([QJSValue(x) for x in a])
            if r.isError(): print("CALLBACK ERROR", r.toString())
    @Slot(str, "QVariant")
    def setSetting(self, k, v):
        self._s = dict(self._s); self._s[k] = v.toVariant() if isinstance(v, QJSValue) else v; self.settingsChanged.emit()
    def answer(self, cmd):
        line = " ".join(cmd)
        for m in MOCK["run"]:
            if line.startswith(m["cmd"]): return m["out"] if isinstance(m["out"], str) else "\n".join(m["out"])
        print("unmocked:", line); return ""
    @Slot("QStringList", QJSValue)
    @Slot("QStringList")
    def run(self, cmd, done=QJSValue()): o = self.answer(cmd); QTimer.singleShot(5, lambda: self.js(done, 0, o, ""))
    @Slot("QStringList", QJSValue, QJSValue, result=int)
    @Slot("QStringList", QJSValue, result=int)
    def stream(self, cmd, line, done=QJSValue()):
        o = self.answer(cmd)
        def go():
            for l in o.splitlines(): self.js(line, l)
            if "--hold" not in argv: self.js(done, 0)
        QTimer.singleShot(5, go); return 1
    @Slot(int, str)
    def send(self, i, t): pass
    @Slot(int)
    def stop(self, i): pass
    @Slot("QStringList", result=bool)
    @Slot("QStringList", str, result=bool)
    def launch(self, cmd, cwd=""): print("launch:", cmd); return True
    @Slot(str, result=str)
    def read(self, p): return "\n".join(MOCK["files"][p]) if p in MOCK["files"] else ""
    @Slot(str, str, result=bool)
    def write(self, p, t): return True
    @Slot(str, result=bool)
    def exists(self, p): return p in MOCK["files"] or p in MOCK["dirs"]
    @Slot(str, result=bool)
    def mkdir(self, p): return True
    @Slot(str, result="QVariantList")
    @Slot(str, bool, result="QVariantList")
    def list(self, d, hidden=False):
        out = []
        for n, size, mime, icon, kind in MOCK["dirs"].get(d, []):
            out.append({"name": n, "path": d + "/" + n, "parent": d, "dir": mime == "inode/directory", "size": size, "mime": mime, "icon": icon, "kind": kind, "link": False, "writable": True, "modified": datetime.datetime(2026, 12, 14, 9, 30)})
        return out
    @Slot(str, result="QVariantMap")
    def info(self, p):
        for e in self.list(p.rsplit("/", 1)[0]):
            if e["path"] == p: return e
        n = p.rsplit("/", 1)[-1]; return {"name": n, "path": p, "parent": p.rsplit("/", 1)[0], "dir": p in MOCK["dirs"], "size": 98213888, "mime": "", "icon": "file", "kind": "File"}
    @Slot(str)
    def copy(self, t): print("copy:", t)
    @Slot(str, result=str)
    def icon(self, n): return "image://orion-icon/" + (n or "orion-install")
    @Slot(str, result=str)
    def fileUrl(self, p):
        local = ROOT / "system" / p.lstrip("/")
        return QUrl.fromLocalFile(str(local if p.startswith("/usr") and local.exists() else p)).toString()
    @Slot(str, result=str)
    def localPath(self, p): return p.replace("file://", "").replace("~", "/home/sam", 1) if p[:1] in "f~" else p

class Icons(QQuickImageProvider):
    def __init__(self): super().__init__(QQuickImageProvider.ImageType.Pixmap)
    def requestPixmap(self, id, size, req):
        d = ROOT / "system/usr/share/icons/Orion/scalable"; s = max(16, req.width(), req.height())
        name = MOCK["icons"].get(id, id)
        for sub in ("apps", "places", "mimetypes"):
            f = d / sub / f"{name}.svg"
            if f.exists(): return QIcon(str(f)).pixmap(QSize(s, s))
        print("no icon:", id); return QIcon(str(d / "apps/orion-install.svg")).pixmap(QSize(s, s))

app = QGuiApplication(sys.argv[:1])
bad = []
from PySide6.QtCore import qInstallMessageHandler
def log(t, c, m):
    if "propagateSizeHints" in m: return
    bad.append(m); print("QML:", m)
qInstallMessageHandler(log)
sysobj = Sys(); qmlRegisterSingletonInstance(Sys, "Orion.Core", 1, 0, "Sys", sysobj)
eng = QQmlApplicationEngine(); eng.addImportPath(str(ROOT / "qml")); eng.addImageProvider("orion-icon", Icons())
eng.load(QUrl.fromLocalFile(str(pathlib.Path(argv[0]).resolve())))
if not eng.rootObjects(): sys.exit("failed to load")
win = eng.rootObjects()[0]
win.setPosition(-4000, 0)
if opt("--size"): w, h = map(int, opt("--size").split("x")); win.resize(w, h)
def evaluate():
    js = opt("--eval")
    if js:
        e = QQmlExpression(eng.contextForObject(win), win, js); e.evaluate()
        if e.hasError(): print("EVAL ERROR", e.error().toString())
def shot():
    win.grabWindow().save(argv[1]); print("saved", argv[1], win.width(), win.height(), "warnings:", len(bad)); app.exit(0)
QTimer.singleShot(500, evaluate); QTimer.singleShot(int(opt("--wait", "1700")), shot)
sys.exit(app.exec())
