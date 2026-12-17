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
img, p = sky([(0, "#262b35"), (1, "#15181f")]); glow(p, 960, 480, 900, "#4a5468", .28)
for i, (x, y, r) in enumerate(((906, 576, 8), (960, 540, 11), (1014, 504, 8))):
    p.setPen(Qt.PenStyle.NoPen); p.setBrush(QColor("#ff8552" if i == 1 else "#c9cfda")); p.drawEllipse(QPointF(x, y), r, r)
p.end(); save(img, "slate.jpg")

# Boot images: soft star sprites the Plymouth script fades and moves.
def sprite(path, size, color, core):
    i = QImage(size, size, QImage.Format.Format_ARGB32); i.fill(Qt.GlobalColor.transparent); p = QPainter(i); p.setRenderHint(QPainter.RenderHint.Antialiasing)
    glow(p, size / 2, size / 2, size / 2, color, .55); p.setPen(Qt.PenStyle.NoPen); p.setBrush(QColor(color)); p.drawEllipse(QPointF(size / 2, size / 2), core, core); p.end(); i.save(str(path))
sprite(ply / "star.png", 96, "#e6ecf8", 9); sprite(ply / "star-warm.png", 120, "#ff8552", 12); sprite(ply / "dust.png", 12, "#aebbd6", 1.2)
i = QImage(4, 4, QImage.Format.Format_ARGB32); i.fill(QColor("#ff8552")); i.save(str(ply / "bar.png")); i.fill(QColor(255, 255, 255, 36)); i.save(str(ply / "track.png"))

def text(path, s, px, color, weight=500, spacing=0):
    from PySide6.QtGui import QFont, QFontMetricsF
    f = QFont("Inter"); f.setPixelSize(px); f.setWeight(QFont.Weight(weight)); f.setLetterSpacing(QFont.SpacingType.AbsoluteSpacing, spacing)
    m = QFontMetricsF(f); i = QImage(int(m.horizontalAdvance(s)) + 8, int(m.height()) + 4, QImage.Format.Format_ARGB32); i.fill(Qt.GlobalColor.transparent)
    p = QPainter(i); p.setFont(f); p.setPen(QColor(color)); p.drawText(i.rect(), Qt.AlignmentFlag.AlignCenter, s); p.end(); i.save(str(path))
text(ply / "word.png", "Orion", 40, "#eceef2", 600, 1)

img = QImage(1920, 1080, QImage.Format.Format_RGB32); img.fill(QColor("#0b0d12")); p = QPainter(img); p.setRenderHint(QPainter.RenderHint.Antialiasing); field(p, 260, 4, .05, .35)
for x, y, r, c in ((888, 318, 11, "#e6ecf8"), (960, 270, 15, "#ff8552"), (1032, 222, 11, "#e6ecf8")): glow(p, x, y, r * 5, c, .35); p.setPen(Qt.PenStyle.NoPen); p.setBrush(QColor(c)); p.drawEllipse(QPointF(x, y), r, r)
p.end(); img.save(str(grub / "background.png"))
print("art done")
