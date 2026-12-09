#!/usr/bin/env python3
"""Generates the shared UI kit art (buttons, plates, slots, gauges, pips) into assets/ui/.

    python3 tools/make_ui_art.py              # writes assets/ui/ui_btn_*.png, ui_plate*.png, ...
    godot --headless --path . --import        # then let Godot write the .import files

Same rules as tools/make_card_art.py (which draws the cards, the panel and the tags): no anti-aliasing,
1px ink outlines, light from the top left, metal ramps of four tones. One texel = one UI unit.
Everything here is drawn by scripts/ui/kit.gd; the 9-patch margins are noted with each piece.
"""
import os
import sys
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_card_art import BRASS, STEEL, INK, rgb, save, rim_depth, rim_side  # noqa: E402

# enamel / face ramps: hi (top row), mid (face), lo (bottom row)
GREEN = ("#a7f070", "#38b764", "#257179")
RED = ("#ef7d57", "#b13e53", "#7a2a44")
BRASS_FACE = ("#ffcd75", "#e0a850", "#c8862e")
STEEL_FACE = ("#566c86", "#3b4668", "#2c3452")
DARK_FACE = ("#2f3a6b", "#1d2342", "#161a33")


def lighter(ramp):
    """Hover: every tone one step up."""
    def up(c, k=.16):
        r, g, b, a = rgb(c)
        return "#%02x%02x%02x" % tuple(int(v + (255 - v) * k) for v in (r, g, b))
    return tuple(up(c) for c in ramp)


def darker(ramp, k=.14):
    def dn(c):
        r, g, b, a = rgb(c)
        return "#%02x%02x%02x" % tuple(int(v * (1 - k)) for v in (r, g, b))
    return tuple(dn(c) for c in ramp)


# ------------------------------------------------------------------------------------------------
# buttons (9-patch: left/right 5, top 6, bottom 7). 16 x 20; the pressed plate sits 2px lower, without its lip.
#   rim  = a metal seat around the face (None: the face runs to the outline)
#   face = hi / mid / lo of the plate or enamel
#   lip  = the 2px edge under the plate (depth)
# ------------------------------------------------------------------------------------------------
def make_btn(name, face, lip, rim=None, state="n", w=16, h=20):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    pressed = state == "p"
    if state == "h":
        face = lighter(face)
        rim = lighter(rim) if rim else None
    if pressed:
        face = darker(face)
    oy = 2 if pressed else 0
    ph = h - oy                                              # the silhouette
    for y in range(ph):
        for x in range(w):
            d = rim_depth(x, y, w, ph, 1)
            if d < 0:
                continue
            body_h = ph if pressed else ph - 2              # rows of the plate itself (the lip hangs below it)
            if d == 0:
                col = INK
            elif not pressed and y >= body_h - 1:            # lip (2 rows above the bottom outline)
                col = lip
            else:
                db = rim_depth(x, y, w, body_h, 1)           # depth inside the plate
                side = rim_side(x, y, w, body_h)
                rw = 2 if rim is not None else 0             # the seat is two rows of metal
                if rim is not None and db <= rw:
                    if db == 1: col = rim[0] if side == "tl" else rim[2]
                    else: col = rim[1] if side == "tl" else rim[3]
                    if pressed: col = rim[2] if db == 1 else rim[3]
                else:
                    top = y - (rw + 1)
                    bot = (body_h - 2 - rw) - y
                    left = x - (rw + 1)
                    if pressed:
                        col = face[2] if (top == 0 or left == 0) else face[1]
                    elif top == 0 or (left == 0 and rim is None):
                        col = face[0]
                    elif bot == 0 or (rim is None and x == w - 2):
                        col = face[2]
                    else:
                        col = face[1]
            px[x, y + oy] = rgb(col)
    if rim is None:                                          # a plain plate is riveted down at its corners
        body_h = ph if pressed else ph - 2
        for cx in (3, w - 5):
            for cy in (3, body_h - 5):
                px[cx, cy + oy] = rgb(face[2]); px[cx + 1, cy + oy] = rgb(face[2])
                px[cx, cy + 1 + oy] = rgb(face[2]); px[cx + 1, cy + 1 + oy] = rgb(lip)
                if not pressed: px[cx, cy + oy] = rgb(face[0])
    save(im, name)


def make_btn_off(name, w=16, h=20):
    """Disabled: a dull plate lying flat (no lip, no light)."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    for y in range(h - 2):
        for x in range(w):
            d = rim_depth(x, y, w, h - 2, 1)
            if d < 0:
                continue
            col = INK if d == 0 else ("#3b4668" if d == 1 else "#262c47")
            px[x, y + 2] = rgb(col)
    save(im, name)


# ------------------------------------------------------------------------------------------------
# plates and slots (9-patch, margin 5). *_line = the white inner line alone, tinted in code.
# ------------------------------------------------------------------------------------------------
def make_plate(name, fill="#0f1226", shade="#0a0c1c", size=16):
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    for y in range(size):
        for x in range(size):
            d = rim_depth(x, y, size, size, 1)
            if d < 0:
                continue
            col = INK if d == 0 else fill
            if d == 2 and rim_side(x, y, size, size) == "tl":
                col = shade                                  # the line's shadow on the plate
            px[x, y] = rgb(col)
    save(im, name)


def make_line(name, size=16, depth=(1,), cut=1, shaded=False):
    """White rows at the given depths. shaded: the far side is 75% grey, so a tint gets a lit and a dark side."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    for y in range(size):
        for x in range(size):
            d = rim_depth(x, y, size, size, cut)
            if d in depth:
                v = 255 if (not shaded or rim_side(x, y, size, size) == "tl") else 190
                px[x, y] = (v, v, v, 255)
    save(im, name)


def make_slot(name, size=16):
    """A recessed square: icon boxes, gear tiles. Dark face, shadow under the top and left edge."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    for y in range(size):
        for x in range(size):
            d = rim_depth(x, y, size, size, 1)
            if d < 0:
                continue
            if d == 0 or d == 3: col = INK
            elif d < 3: col = "#333c57"                      # the rim (covered by ui_slot_line when tinted)
            elif d == 4 and rim_side(x, y, size, size) == "tl": col = "#0f1226"
            else: col = "#171b33"
            px[x, y] = rgb(col)
    save(im, name)


def make_nameplate(name, line="#c8862e", fill="#0f1226", w=16, h=12):
    """The cards' name plate: a dark band, a line along the top and bottom, a rivet at either end. 3-slice, caps 6."""
    im = Image.new("RGBA", (w, h + 2), (0, 0, 0, 0))
    px = im.load()
    for y in range(h):
        for x in range(w):
            px[x, y] = rgb(line if y in (0, h - 1) else fill)
    for x in range(w):                                       # its shadow on what lies under it
        px[x, h] = (0, 0, 0, 77)
        px[x, h + 1] = (0, 0, 0, 77)
    for x0 in (3, w - 5):
        for yy in (h // 2 - 1, h // 2):
            px[x0, yy] = rgb(line); px[x0 + 1, yy] = rgb(line)
    save(im, name)


# ------------------------------------------------------------------------------------------------
# gauges: a brass tube (9-patch, margin 4) and the fills' tiles
# ------------------------------------------------------------------------------------------------
def make_gauge(name, ramp=BRASS, size=12):
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    for y in range(size):
        for x in range(size):
            d = rim_depth(x, y, size, size, 1)
            if d < 0:
                continue
            if d == 0 or d == 2: col = INK
            elif d == 1: col = ramp[1] if rim_side(x, y, size, size) == "tl" else ramp[2]
            else: col = "#0f101c"
            px[x, y] = rgb(col)
    px[1, 1] = rgb(ramp[0])
    save(im, name)


def make_xp(name):
    """8 x 10 tile of the experience bar: blue with a light notch every 8px."""
    im = Image.new("RGBA", (8, 10), rgb("#41a6f6"))
    px = im.load()
    for x in range(8):
        px[x, 0] = rgb("#73eff7")
        px[x, 9] = rgb("#29366f")
        px[x, 8] = rgb("#3b5dc9")
    for y in range(1, 8):
        px[6, y] = rgb("#73eff7"); px[7, y] = rgb("#73eff7")
    save(im, name)


def make_pip(name, ramp):
    """7 x 6 step of a training track."""
    im = Image.new("RGBA", (7, 6), rgb(INK))
    px = im.load()
    for y in range(1, 5):
        for x in range(1, 6):
            px[x, y] = rgb(ramp[1])
    for x in range(1, 6):
        px[x, 1] = rgb(ramp[0])
        px[x, 4] = rgb(ramp[2])
    save(im, name)


def main():
    kinds = {
        "primary": dict(face=GREEN, lip="#7a4a1e", rim=BRASS),
        "danger": dict(face=RED, lip="#7a4a1e", rim=BRASS),
        "secondary": dict(face=BRASS_FACE, lip="#7a4a1e", rim=None),
        "neutral": dict(face=STEEL_FACE, lip="#1f2438", rim=None),
        "slot": dict(face=DARK_FACE, lip="#7a4a1e", rim=BRASS),
    }
    for kind, k in kinds.items():
        for st in "nhp":
            make_btn("ui_btn_%s_%s" % (kind, st), k["face"], k["lip"], k["rim"], st)
    make_btn_off("ui_btn_off")
    make_plate("ui_plate")
    make_line("ui_plate_line")
    make_slot("ui_slot")
    make_line("ui_slot_line", depth=(1, 2), shaded=True)
    make_nameplate("ui_nameplate")
    make_gauge("ui_gauge")
    make_xp("ui_xp")
    make_pip("ui_pip_on", GREEN)
    make_pip("ui_pip_off", ("#566c86", "#46527a", "#333c57"))
    print("ui kit art written")


if __name__ == "__main__":
    sys.exit(main())
