#!/usr/bin/env python3
"""ui_font.py <folder with Selawik> <output folder> : the fonts Windows apps get.

Selawik is Microsoft's free font with the letter widths of Segoe UI (SIL Open Font License 1.1). Wine only smooths letters
at sizes the font itself allows, and Selawik says no to the small ones, so this says yes to all of them. The licence wants
changed versions to carry another name. "Orion UI Dialog" has the line height of Tahoma, which old dialogs are laid out for."""
import pathlib, sys
from fontTools.ttLib import TTFont
src, out = map(pathlib.Path, sys.argv[1:]); out.mkdir(parents=True, exist_ok=True)
for file, family, dialog in (("selawk", "Orion UI", 0), ("selawkb", "Orion UI", 0), ("selawkl", "Orion UI", 0), ("selawksb", "Orion UI", 0), ("selawksl", "Orion UI", 0), ("selawk", "Orion UI Dialog", 1), ("selawkb", "Orion UI Dialog", 1)):
    f = TTFont(src / (file + ".ttf"))
    if "gasp" not in f:
        from fontTools.ttLib import newTable
        f["gasp"] = newTable("gasp"); f["gasp"].version = 1
    f["gasp"].gaspRange = {0xFFFF: 0x000F}
    for n in f["name"].names:
        if n.nameID in (1, 3, 4, 6, 16): n.string = n.toUnicode().replace("Selawik", family.replace(" ", "") if n.nameID == 6 else family)
    if dialog:
        e = f["head"].unitsPerEm; up, down = round(e * 0.985), round(e * 0.222)
        f["hhea"].ascent, f["hhea"].descent, f["hhea"].lineGap = up, -down, 0
        o = f["OS/2"]; o.usWinAscent, o.usWinDescent, o.sTypoAscender, o.sTypoDescender, o.sTypoLineGap = up, down, up, -down, 0
    name = f"{family.replace(' ', '')}-{file}.ttf"; f.save(out / name); print(name, f["name"].getDebugName(4))
