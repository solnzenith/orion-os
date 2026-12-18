"""Paints wallpapers and boot images with Qt. Usage: make_art.py <wallpaper dir> <plymouth dir> <grub dir>"""
import math, pathlib, random, sys
from PySide6.QtCore import QPointF, QRectF, Qt
from PySide6.QtGui import QColor, QGuiApplication, QImage, QLinearGradient, QPainter, QPainterPath, QPen, QRadialGradient

app = QGuiApplication(["art", "-platform", "offscreen"])
walls, ply, grub = (pathlib.Path(p) for p in sys.argv[1:4])
for d in (walls, ply, grub): d.mkdir(parents=True, exist_ok=True)
W, H = 1920, 1080

# The constellation as it stands in the sky. Coordinates are fractions of its own box.
STARS = {"betelgeuse": (.16, .12, 5.2, "#ffb08a"), "bellatrix": (.80, .19, 3.4, "#cfe0ff"), "alnitak": (.40, .545, 3.6, "#dbe7ff"),
         "alnilam": (.50, .50, 3.9, "#e6eeff"), "mintaka": (.60, .455, 3.4, "#dbe7ff"), "saiph": (.28, .90, 3.3, "#cfe0ff"), "rigel": (.88, .86, 5.4, "#bcd4ff"),
         "meissa": (.46, .0, 2.3, "#e4ecff")}
LINES = [("betelgeuse", "meissa"), ("meissa", "bellatrix"), ("betelgeuse", "alnitak"), ("bellatrix", "mintaka"), ("alnitak", "alnilam"), ("alnilam", "mintaka"), ("alnitak", "saiph"), ("mintaka", "rigel")]

def glow(p, x, y, r, color, alpha):
    c = QColor(color); g = QRadialGradient(QPointF(x, y), r)
    for t in range(0, 11):
        k = t / 10; c.setAlphaF(alpha * (1 - k) ** 2.4); g.setColorAt(k, c)
    p.fillRect(QRectF(x - r, y - r, 2 * r, 2 * r), g)

def grain(img, amount, seed):
    """Dither so dark gradients do not band."""
    rnd = random.Random(seed); t = QImage(256, 256, QImage.Format.Format_ARGB32)
    for y in range(256):
        for x in range(256):
            t.setPixelColor(x, y, QColor(255, 255, 255, rnd.randint(0, amount)) if rnd.random() < .5 else QColor(0, 0, 0, rnd.randint(0, amount)))
    p = QPainter(img); p.drawTiledPixmap if False else None
    for y in range(0, img.height(), 256):
        for x in range(0, img.width(), 256): p.drawImage(x, y, t)
    p.end()

def sky(stops):
    img = QImage(W, H, QImage.Format.Format_RGB32); p = QPainter(img)
    g = QLinearGradient(0, 0, 0, H)
    for at, c in stops: g.setColorAt(at, QColor(c))
    p.fillRect(img.rect(), g); p.setRenderHint(QPainter.RenderHint.Antialiasing)
    return img, p

def field(p, n, seed, lo=.1, hi=.6, ymax=1.0):
    rnd = random.Random(seed); p.setPen(Qt.PenStyle.NoPen)
    for _ in range(n):
        c = QColor(rnd.choice(["#ffffff", "#dbe6ff", "#ffe9dc"])); c.setAlphaF(rnd.uniform(lo, hi) * rnd.random())
        p.setBrush(c); r = rnd.choice([.6, .7, .8, 1.1]); p.drawEllipse(QPointF(rnd.random() * W, rnd.random() * H * ymax), r, r)

def constellation(p, x, y, w, h, lines=.16, k=1.0):
    at = lambda s: QPointF(x + STARS[s][0] * w, y + STARS[s][1] * h)
    pen = QPen(QColor(255, 255, 255, int(255 * lines)), 1.2); p.setPen(pen)
    for a, b in LINES: p.drawLine(at(a), at(b))
    for s, (_, _, r, c) in STARS.items():
        q = at(s); glow(p, q.x(), q.y(), r * 9 * k, c, .5); p.setPen(Qt.PenStyle.NoPen); p.setBrush(QColor(c)); p.drawEllipse(q, r * .62 * k, r * .62 * k)

def ridge(p, base, amp, seed, color):
    rnd = random.Random(seed); ph = [rnd.random() * 6.28 for _ in range(5)]; path = QPainterPath(QPointF(0, H))
    for x in range(0, W + 8, 8):
        path.lineTo(x, base + amp * sum(math.sin(x * f / W * 6.28 + ph[i]) / (i + 1.2) for i, f in enumerate((1.1, 2.3, 4.7, 9.1, 17))))
    path.lineTo(W, H); p.setPen(Qt.PenStyle.NoPen); p.setBrush(QColor(color)); p.drawPath(path)

def save(img, name):
    grain(img, 5, 7); img.save(str(walls / name), "JPG", 93)

# Belt: the default. Quiet blue night, Orion off to the right, a warm horizon.
img, p = sky([(0, "#0b0f1a"), (.45, "#152036"), (.78, "#3a3a56"), (.93, "#8a5a5c"), (1, "#c97a56")])
glow(p, 1330, 560, 620, "#5f7fd0", .22); glow(p, 1250, 640, 330, "#d46a9a", .16)
field(p, 900, 3, ymax=.82); constellation(p, 1080, 130, 440, 620)
ridge(p, 935, 34, 11, "#1a1c2a"); ridge(p, 990, 26, 5, "#10121b"); p.end(); save(img, "belt.jpg")

# Nebula: the M42 cloud.
img, p = sky([(0, "#0a0c14"), (1, "#14121f")])
rnd = random.Random(21)
for i in range(70):
    t = i / 70; x = 560 + t * 820 + rnd.gauss(0, 90); y = 760 - t * 470 + rnd.gauss(0, 80)
    glow(p, x, y, rnd.uniform(160, 420), rnd.choice(["#c2487e", "#7a4fc4", "#3f6fd0", "#e07a5a", "#3aa0b0"]), rnd.uniform(.04, .12))
field(p, 1300, 9); p.end(); save(img, "nebula.jpg")

# Dawn: light theme companion.
img, p = sky([(0, "#b9cfe8"), (.45, "#dfe3ea"), (.75, "#f7d9c6"), (1, "#f3b392")])
glow(p, 960, 900, 700, "#fff1dc", .75)
for base, amp, s, c in ((800, 38, 2, "#cbb7bd"), (880, 34, 8, "#a3949f"), (965, 28, 14, "#6f6877")): ridge(p, base, amp, s, c)
p.end(); save(img, "dawn.jpg")

# Slate: plain and calm for small or old screens.
def logo(p, x, y, size):
    from PySide6.QtSvg import QSvgRenderer
    QSvgRenderer(str(pathlib.Path(__file__).resolve().parent.parent / "qml/Orion/Shell/logo.svg")).render(p, QRectF(x - size / 2, y - size / 2, size, size))
img, p = sky([(0, "#1c2430"), (1, "#10141b")]); glow(p, 960, 500, 900, "#2f5f9a", .22); p.setOpacity(.9); logo(p, 960, 520, 150); p.end(); save(img, "slate.jpg")

# Boot images: the logo, and a ring that fills and empties while it turns, one picture for each step.
def blank(n): i = QImage(n, n, QImage.Format.Format_ARGB32); i.fill(Qt.GlobalColor.transparent); return i
for name, k in (("", 1), ("-2x", 2)):
    i = blank(168 * k); p = QPainter(i); p.setRenderHint(QPainter.RenderHint.Antialiasing); logo(p, 84 * k, 84 * k, 168 * k); p.end(); i.save(str(ply / f"logo{name}.png"))
    for f in range(STEPS := 75):
        t = f / STEPS; ease = lambda v: v * v * (3 - 2 * v)
        head, tail = ease(min(1, t / .62)), ease(max(0, (t - .38) / .62)); start = 360 * t + 360 * tail; sweep = 14 + 300 * (head - tail)
        i = blank(44 * k); p = QPainter(i); p.setRenderHint(QPainter.RenderHint.Antialiasing)
        pen = QPen(QColor("#ffffff"), 3.6 * k); pen.setCapStyle(Qt.PenCapStyle.RoundCap); p.setPen(pen)
        p.drawArc(QRectF(5 * k, 5 * k, 34 * k, 34 * k), int((90 - start) * 16), int(-sweep * 16)); p.end(); i.save(str(ply / f"ring{name}-{f}.png"))

# Boot menu background
img = QImage(1920, 1080, QImage.Format.Format_RGB32); img.fill(QColor("#000000")); p = QPainter(img); p.setRenderHint(QPainter.RenderHint.Antialiasing); logo(p, 960, 320, 170)
p.end(); img.save(str(grub / "background.png"))
print("art done")
