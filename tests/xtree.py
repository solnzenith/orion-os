"""Lists the windows X programs have open, also those nobody can see."""
import ctypes as C, os
os.environ.setdefault("DISPLAY", ":0")
x = C.CDLL("libX11.so.6"); x.XOpenDisplay.restype = C.c_void_p; d = C.c_void_p(x.XOpenDisplay(None)); W = C.c_ulong
handler = C.CFUNCTYPE(C.c_int, C.c_void_p, C.c_void_p)(lambda *a: 0); x.XSetErrorHandler(handler)
x.XDefaultRootWindow.restype = W
class Hint(C.Structure): _fields_ = [("name", C.c_char_p), ("cls", C.c_char_p)]
class Attr(C.Structure): _fields_ = [(n, C.c_int) for n in "x y width height border depth".split()] + [("visual", C.c_void_p), ("root", W)] + [(n, C.c_int) for n in "klass bit win store".split()] + [("planes", W), ("pixel", W), ("under", C.c_int), ("cmap", W), ("installed", C.c_int), ("state", C.c_int), ("all", C.c_long), ("your", C.c_long), ("no", C.c_long), ("override", C.c_int), ("screen", C.c_void_p)]
r, p, kids, n = W(), W(), C.POINTER(W)(), C.c_uint()
x.XQueryTree(d, W(x.XDefaultRootWindow(d)), C.byref(r), C.byref(p), C.byref(kids), C.byref(n))
for i in range(n.value):
    a, h, name = Attr(), Hint(), C.c_char_p(); w = W(kids[i])
    if not x.XGetWindowAttributes(d, w, C.byref(a)) or a.width < 20: continue
    x.XGetClassHint(d, w, C.byref(h)); x.XFetchName(d, w, C.byref(name))
    if h.cls: print(("shown " if a.state == 2 else "hidden") + (" popup" if a.override else ""), f"{a.width}x{a.height}+{a.x}+{a.y}", h.cls.decode(), "|", (name.value or b"").decode(errors="replace"))
