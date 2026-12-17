"""xgrab.py <part of a class name> <file.png> : what an X program has drawn, whether or not it reached the screen."""
import ctypes as C, os, struct, sys, zlib
os.environ.setdefault("DISPLAY", ":0")
src = open("/tmp/xtree.py").read().split("for i in range(n.value)")[0]; exec(src)
class Image(C.Structure): _fields_ = [("width", C.c_int), ("height", C.c_int), ("xoff", C.c_int), ("format", C.c_int), ("data", C.POINTER(C.c_char)), ("order", C.c_int), ("unit", C.c_int), ("bo", C.c_int), ("pad", C.c_int), ("depth", C.c_int), ("stride", C.c_int), ("bpp", C.c_int)]
x.XGetImage.restype = C.POINTER(Image)
for i in range(n.value):
    a, h = Attr(), Hint(); w = W(kids[i])
    if not x.XGetWindowAttributes(d, w, C.byref(a)) or a.state != 2 or a.width < 300: continue
    x.XGetClassHint(d, w, C.byref(h))
    if not h.cls or sys.argv[1] not in h.cls.decode(): continue
    g = x.XGetImage(d, w, 0, 0, a.width, a.height, C.c_ulong(0xffffffffffffffff), 2)
    if not g: continue
    g = g.contents; raw = C.string_at(g.data, g.stride * g.height); rows = []
    for yy in range(0, g.height, 2):
        r = raw[yy * g.stride:(yy + 1) * g.stride]; line = bytearray(len(range(0, g.width, 2)) * 3)
        line[0::3], line[1::3], line[2::3] = r[2::8], r[1::8], r[0::8]; rows.append(b"\0" + bytes(line))
    def part(t, b): return struct.pack(">I", len(b)) + t + b + struct.pack(">I", zlib.crc32(t + b))
    open(sys.argv[2], "wb").write(b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", len(range(0, g.width, 2)), len(rows), 8, 2, 0, 0, 0)) + part(b"IDAT", zlib.compress(b"".join(rows), 9)) + part(b"IEND", b""))
    print("drawn", g.width, g.height); break
