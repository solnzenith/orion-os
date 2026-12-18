"""Draws Orion's app icon set as SVG. One plate shape, one light direction, one glyph weight."""
import pathlib, sys
out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)

INK = "#ffffff"
def icon(name, top, bottom, glyph):
    (out / f"{name}.svg").write_text(f'''<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
<defs><linearGradient id="p" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>
<linearGradient id="e" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity=".38"/><stop offset=".4" stop-color="#ffffff" stop-opacity=".04"/></linearGradient></defs>
<rect x="6" y="6" width="116" height="116" rx="30" fill="url(#p)"/>
<rect x="7" y="7" width="114" height="114" rx="29" fill="none" stroke="url(#e)" stroke-width="2"/>
{glyph}
</svg>
''', encoding="utf-8", newline="\n")

def S(d, w=7, c=INK, o=1): return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" stroke-opacity="{o}"/>'
def F(d, c=INK, o=1): return f'<path d="{d}" fill="{c}" fill-opacity="{o}"/>'
def C(x, y, r, c=INK, o=1): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}" fill-opacity="{o}"/>'
def R(x, y, w, h, r, c=INK, o=1): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{c}" fill-opacity="{o}"/>'

icon("orion-files", "#5aa2ff", "#2f6fe0", F("M28 46a7 7 0 0 1 7-7h17l8 8h33a7 7 0 0 1 7 7v4H28z", "#cfe2ff") + R(28, 54, 72, 37, 7))
icon("orion-settings", "#7d8798", "#4a5262",
     "".join(f'<rect x="58.500" y="27" width="11" height="17" rx="4" fill="#fff" transform="rotate({a} 64 64)"/>' for a in range(0, 360, 45))
     + '<circle cx="64" cy="64" r="20" fill="none" stroke="#fff" stroke-width="11"/>')
icon("orion-store", "#ff9a5c", "#ec5f3a", F("M36 50h56l5 43a6 6 0 0 1-6 6H37a6 6 0 0 1-6-6z") + S("M50 58V44a14 14 0 0 1 28 0v14", 6, "#ffd9c4") + S("M50 58v-8M78 58v-8", 6, "#ec5f3a"))
icon("orion-terminal", "#3a404d", "#1d2129", S("M38 48l18 16l-18 16", 8) + S("M66 82h24", 8, "#4cb4ff"))
icon("orion-notes", "#ffd767", "#f2b02e", R(35, 30, 58, 68, 8) + S("M47 50h34M47 64h34M47 78h20", 5, "#d18f14"))
icon("orion-calculator", "#4c5463", "#2b303b", R(36, 30, 56, 18, 5, "#cfe9ff") + "".join(R(36 + 20 * c, 56 + 15 * r, 16, 11, 4, "#4cb4ff" if c == 2 else "#ffffff", 1 if c == 2 else .88) for r in range(3) for c in range(3)))
icon("orion-photos", "#f07ab8", "#b04fd0", C(83, 45, 9, "#ffe2a8") + F("M26 90l26-34l20 24l10-11l20 21a6 6 0 0 1-5 8H31a6 6 0 0 1-5-8z"))
icon("orion-media", "#ff6f7d", "#d93658", F("M50 39a5 5 0 0 1 7.500-4.300l38 24.500a5 5 0 0 1 0 8.600l-38 24.500A5 5 0 0 1 50 88z"))
icon("orion-monitor", "#4fcf9b", "#1f9a74", S("M26 68h17l9-26l15 46l11-30l6 10h18", 7))
icon("orion-paint", "#8f8bff", "#5d52dd", F("M86 30c5-4 12 3 8 8L66 72L54 60z") + F("M50 65l12 12c-2 14-16 20-31 17c8-4 5-11 8-19c2-6 7-9 11-10z", "#ffd767"))
icon("orion-clock", "#f7f8fa", "#d3d8e0", C(64, 64, 34, "#232730") + S("M64 43v21l13 9", 6) + C(64, 64, 4, "#4cb4ff"))
icon("orion-snip", "#4fc7d9", "#2389ad", S("M46 30v52h52M30 46h52v52", 8))
icon("orion-camera", "#5d6677", "#333946", F("M30 50a7 7 0 0 1 7-7h11l6-9h20l6 9h11a7 7 0 0 1 7 7v36a7 7 0 0 1-7 7H37a7 7 0 0 1-7-7z") + C(64, 67, 16, "#333946") + C(64, 67, 9, "#7fa8ff"))
icon("orion-android", "#8fdc6a", "#4bae4f", F("M34 78a30 30 0 0 1 60 0z") + S("M46 46l7 10M82 46l-7 10", 5) + C(52, 67, 3.5, "#4bae4f") + C(76, 67, 3.5, "#4bae4f"))
icon("orion-windows", "#4cb4ff", "#1668d6", R(30, 36, 68, 56, 8) + R(30, 36, 68, 15, 6, "#bfe3ff") + C(40, 43.5, 2.8, "#1668d6") + C(49, 43.5, 2.8, "#1668d6") + R(40, 61, 30, 6, 3, "#4cb4ff") + R(40, 74, 44, 6, 3, "#bfe3ff"))
icon("orion-install", "#b29bff", "#7558e0", S("M64 32v40M46 56l18 18l18-18", 8) + S("M34 82v8a6 6 0 0 0 6 6h48a6 6 0 0 0 6-6v-8", 8))

# The logo: the O of Orion, sliced along the slope of the three stars in Orion's belt, its halves slid a little past each other.
MARK = '<path d="M27.97 95.74A53 53 0 0 0 113.41 33.66L93.87 47.86A29 29 0 0 1 47.51 81.54Z" fill="url(#a)"/><path d="M14.59 94.34A53 53 0 0 1 100.03 32.26L80.49 46.46A29 29 0 0 0 34.13 80.14Z" fill="url(#b)"/>'
SHADES = '<linearGradient id="a" x1="20" y1="100" x2="108" y2="60" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#0a5bd8"/><stop offset="1" stop-color="#17a6f5"/></linearGradient>\n<linearGradient id="b" x1="20" y1="70" x2="104" y2="20" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#1b86ee"/><stop offset="1" stop-color="#5fe0ff"/></linearGradient>'
(out / "orion-logo.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">\n<defs>{SHADES}</defs>\n{MARK}\n</svg>\n', encoding="utf-8", newline="\n")
icon("orion-setup", "#1f2430", "#0d1017", f'<defs>{SHADES}</defs><g transform="translate(64 64) scale(.66) translate(-64 -64)">{MARK}</g>')
print(len(list(out.glob("*.svg"))), "icons")
