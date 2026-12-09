#!/usr/bin/env python3
"""Generates the pixel art of the level-up cards and the overlay panel into assets/ui/.

    python3 tools/make_card_art.py            # writes assets/ui/ui_*.png
    godot --headless --path . --import        # then let Godot write the .import files

Everything is drawn by rule (no anti-aliasing, hard edges, light from the top left) so the look can be
retuned here: palettes in KINDS, sizes in the calls at the bottom. One texel = one UI unit of hud.gd.
Naming: ui_<part>_<kind>[_<size>].png, kind = common | rare | passive | strat.
"""
import math
import os
import sys
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui")
INK = "#0f101c"


def rgb(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# metal ramps: hi, mid, lo, dk (light from the top left)
BRASS = ("#fff1b8", "#ffcd75", "#c8862e", "#7a4a1e")
STEEL = ("#c9d6e6", "#8a9cb8", "#566c86", "#333c57")
CYAN = ("#d5fbff", "#73eff7", "#3b9ab0", "#1b5a6e")
COPPER = ("#ffc49a", "#ef7d57", "#b0483c", "#6a2630")

KINDS = {
    # frame: the card's rim; inlay: the two middle rows of the rim (None = same metal); cap: corner plates
    # stud: the 3x3 stone in a corner; pin: an inner hairline; ring / gear: the medallion; face / halo: behind the icon
    "common": dict(frame=STEEL, inlay=None, cap=STEEL, stud=BRASS, pin=None, ring=BRASS, gear=BRASS,
                   face="#1d2342", face2="#161a33", tick="#566c86", halo="#2f3a6b"),
    "rare": dict(frame=BRASS, inlay=None, cap=BRASS, stud=("#ffb3c1", "#e0577a", "#b13e53", "#5d275d"), pin="#c8862e",
                 ring=BRASS, gear=BRASS, face="#35184a", face2="#27103a", tick="#c8862e", halo="#6d3388"),
    "passive": dict(frame=BRASS, inlay=CYAN, cap=BRASS, stud=CYAN, pin=None, ring=CYAN, gear=STEEL,
                    face="#0f2b40", face2="#0b2032", tick="#3b9ab0", halo="#1f5a78"),
    "strat": dict(frame=COPPER, inlay=None, cap=COPPER, stud=BRASS, pin=None, ring=COPPER, gear=BRASS,
                  face="#33200f", face2="#26170a", tick="#b0483c", halo="#7a5220"),
}


def save(im, name):
    os.makedirs(OUT, exist_ok=True)
    im.save(os.path.join(OUT, name + ".png"))


# ------------------------------------------------------------------------------------------------
# rims (9-patch): depth 0 = outline, 1..band = metal, band+1 = inner outline, deeper = open (or fill)
# ------------------------------------------------------------------------------------------------
def rim_depth(x, y, w, h, c):
    """How many texels (x, y) lies inside a w x h plate whose corners are cut by c. Negative = outside."""
    dx = min(x, w - 1 - x)
    dy = min(y, h - 1 - y)
    return min(dx, dy, dx + dy - c)


def rim_side(x, y, w, h):
    """'tl' = faces the light, 'br' = faces away."""
    dl, dr, dt, db = x, w - 1 - x, y, h - 1 - y
    m = min(dl, dr, dt, db)
    if m == dt or m == dl:
        if (m == dt and dr < dt + 1) or (m == dl and db < dl + 1):
            return "br"
        return "tl"
    return "br"


def stud(px, x0, y0, ramp):
    """3x3 rivet / stone with a 1px dark seat."""
    hi, mid, lo, dk = [rgb(c) for c in ramp]
    for yy in range(-1, 4):
        for xx in range(-1, 4):
            if (xx in (-1, 3)) and (yy in (-1, 3)):
                continue
            px[x0 + xx, y0 + yy] = rgb(INK)
    for yy in range(3):
        for xx in range(3):
            px[x0 + xx, y0 + yy] = mid
    px[x0, y0] = hi
    px[x0 + 1, y0] = hi
    px[x0, y0 + 1] = hi
    px[x0 + 2, y0 + 2] = dk
    px[x0 + 2, y0 + 1] = lo
    px[x0 + 1, y0 + 2] = lo


def make_rim(name, ramp, inlay=None, cap=None, studs=None, pin=None, size=40, margin=2, band=4, cut=3, fill=None,
             cap_size=9):
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    w = size - 2 * margin
    hi, mid, lo, dk = [rgb(c) for c in ramp]
    for y in range(w):
        for x in range(w):
            d = rim_depth(x, y, w, w, cut)
            if d < 0:
                continue
            side = rim_side(x, y, w, w)
            col = None
            if d == 0 or d == band + 1:
                col = rgb(INK)
            elif d <= band:
                k = d - 1                                   # 0 = outermost row of the metal
                if side == "tl":
                    col = hi if k == 0 else (lo if k == band - 1 else mid)
                else:
                    col = dk if k == 0 else (mid if k == band - 1 else lo)
                if inlay is not None and 0 < k < band - 1:
                    col = rgb(inlay[1]) if side == "tl" else rgb(inlay[2])
                    if side == "tl" and k == 1:
                        col = rgb(inlay[1])
            elif pin is not None and d == band + 3:
                col = rgb(pin) if side == "br" else rgb(pin, 255)
            elif fill is not None:
                col = rgb(fill)
            if col is not None:
                px[margin + x, margin + y] = col
    # corner plates
    for cx in (0, 1):
        for cy in (0, 1):
            if cap is not None:
                chi, cmid, clo, cdk = [rgb(c) for c in cap]
                n = cap_size
                for yy in range(n):
                    for xx in range(n):
                        x = xx if cx == 0 else w - 1 - xx
                        y = yy if cy == 0 else w - 1 - yy
                        if rim_depth(x, y, w, w, cut) < 0:
                            continue
                        edge_out = rim_depth(x, y, w, w, cut) == 0
                        edge_in = xx == n - 1 or yy == n - 1
                        if edge_out or edge_in:
                            col = rgb(INK)
                        else:
                            lit = (x + y) < (w - 1)          # above the falling diagonal: lit
                            col = cmid
                            d2 = rim_depth(x, y, w, w, cut)
                            if d2 == 1:
                                col = chi if rim_side(x, y, w, w) == "tl" else cdk
                            elif xx == n - 2 or yy == n - 2:
                                col = clo if lit else cmid
                        px[margin + x, margin + y] = col
            if studs is not None:
                o = 3 if cap is not None else 2
                x0 = o if cx == 0 else w - o - 3
                y0 = o if cy == 0 else w - o - 3
                stud(px, margin + x0, margin + y0, studs)
    save(im, name)


def make_sel(name, size=40, margin=2, cut=3):
    """White 2px line hugging the outside of a rim: hover outline and glow (tinted in code)."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    w = size - 2 * margin
    for y in range(size):
        for x in range(size):
            inner = rim_depth(x - margin, y - margin, w, w, cut)
            outer = rim_depth(x, y, size, size, cut + 1)
            if inner < 0 and outer >= 0:
                px[x, y] = (255, 255, 255, 255)
    save(im, name)


# ------------------------------------------------------------------------------------------------
# medallion: halo (dither) + ring + clock face; the gear's teeth turn around it (8 frames = one tooth)
# ------------------------------------------------------------------------------------------------
def lit(dx, dy):
    """-1..1: how much a surface whose normal points to (dx, dy) faces the light at the top left."""
    n = math.hypot(dx, dy) or 1.0
    return (-dx - dy) / n / math.sqrt(2)


def make_medallion(name, k, r_face, r_ring, r_halo):
    size = 2 * (r_halo + 2)
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    c = size / 2.0
    hi, mid, lo, dk = [rgb(x) for x in k["ring"]]
    for y in range(size):
        for x in range(size):
            dx, dy = x + .5 - c, y + .5 - c
            r = math.hypot(dx, dy)
            col = None
            if r <= r_face - 1:
                col = rgb(k["face"])
                if lit(dx, dy) < -.25 and r > r_face - 7:   # the far side of the dish is in shade
                    col = rgb(k["face2"])
                if r > r_face - 2 and lit(dx, dy) > .1:      # the rim throws a shadow onto the near side
                    col = rgb(k["face2"])
            elif r <= r_face:
                col = dk
            elif r <= r_ring - 1:
                l = lit(dx, dy)
                col = hi if l > .45 else (lo if l < -.45 else mid)
                if r <= r_face + 1 and l > -.45:
                    col = lo if l > .45 else mid
                    if l > .45: col = mid
            elif r <= r_ring:
                col = rgb(INK)
            elif r <= r_halo:
                near = r <= (r_ring + r_halo) / 2.0 + 1
                if near or (x + y) % 2 == 0:
                    col = rgb(k["halo"])
            if col is not None:
                px[x, y] = col
    # hour marks: long at 12/3/6/9
    for i in range(12):
        a = i * math.pi / 6
        n = 4 if i % 3 == 0 else 2
        for j in range(n):
            rr = r_face - 3 - j
            x = int(math.floor(c + math.sin(a) * rr))
            y = int(math.floor(c - math.cos(a) * rr))
            px[x, y] = rgb(k["tick"])
            if i % 3 == 0:                                   # 2 wide
                if i % 6 == 0: px[x - 1 if math.sin(a) >= 0 and x > c else x + 0, y] = rgb(k["tick"])
    save(im, name)


def gear_mask(size, r_out, r_root, teeth, phase, duty=.5):
    c = size / 2.0
    m = [[False] * size for _ in range(size)]
    pitch = 2 * math.pi / teeth
    for y in range(size):
        for x in range(size):
            dx, dy = x + .5 - c, y + .5 - c
            r = math.hypot(dx, dy)
            a = (math.atan2(dy, dx) - phase) % pitch / pitch
            m[y][x] = r <= (r_out if a < duty else r_root)
    return m


def make_gear(name, ramp, r_out, r_root, r_hole, teeth, frames=8, size=None, hub=None):
    size = size or 2 * (r_out + 2)
    sheet = Image.new("RGBA", (size * frames, size), (0, 0, 0, 0))
    px = sheet.load()
    hi, mid, lo, dk = [rgb(x) for x in ramp]
    c = size / 2.0
    for f in range(frames):
        m = gear_mask(size, r_out, r_root, teeth, f / float(frames) * 2 * math.pi / teeth)
        for y in range(size):
            for x in range(size):
                if not m[y][x]:
                    continue
                dx, dy = x + .5 - c, y + .5 - c
                r = math.hypot(dx, dy)
                if r < r_hole:
                    continue
                edge = False
                for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + ax, y + ay
                    if xx < 0 or yy < 0 or xx >= size or yy >= size or not m[yy][xx]:
                        edge = True
                if edge or (r_hole > 0 and r < r_hole + 1):
                    col = rgb(INK)
                else:
                    l = lit(dx, dy)
                    col = hi if l > .5 else (lo if l < -.3 else mid)
                    if hub is not None and r < hub:
                        col = lo if l > 0 else dk
                px[f * size + x, y] = col
    save(sheet, name)


# ------------------------------------------------------------------------------------------------
# tags (3-slice, 18 high, caps 10 wide) and the key cap
# ------------------------------------------------------------------------------------------------
def make_tag(name, kind):
    w, h, cap = 26, 18, 11
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()

    def put(x, y, col):
        if 0 <= x < w and 0 <= y < h:
            px[x, y] = rgb(col) if isinstance(col, str) else col

    if kind == "rare":                                       # gold ribbon, tails folded behind
        hi, mid, lo, dk = BRASS
        for side in (0, 1):
            for xx in range(8):                              # tail: rows 4..16, a V cut into its end
                x = xx if side == 0 else w - 1 - xx
                for y in range(4, 17):
                    notch = 3 - abs(y - 10) if xx < 4 else -1
                    if xx <= notch - 1:
                        continue
                    edge = y in (4, 16) or xx == notch or (xx == 0 and notch < 0) or (xx < 4 and xx - 1 < notch - 0 and xx >= notch and abs(y - 10) <= 3 and xx == max(0, notch))
                    put(x, y, INK if edge else (dk if y > 13 else lo))
        for x in range(5, w - 5):                            # body: rows 0..14
            for y in range(0, 15):
                edge = y in (0, 14) or x in (5, w - 6)
                col = INK if edge else (hi if y == 1 else (lo if y == 13 else mid))
                put(x, y, col)
        for side in (0, 1):                                  # the fold's little shadow triangle
            x = 5 if side == 0 else w - 6
            put(x, 15, INK); put(x, 16, INK)
    elif kind == "passive":                                  # enamel plate in a brass seat
        for x in range(w):
            for y in range(16):
                d = rim_depth(x, y, w, 16, 2)
                if d < 0:
                    continue
                if d == 0: col = INK
                elif d == 1: col = BRASS[1] if (y < 8) else BRASS[2]
                elif y == 2: col = CYAN[0]
                elif y == 13: col = CYAN[2]
                else: col = CYAN[1]
                put(x, y, col)
    elif kind == "strat":                                    # red banner with arrow ends
        for y in range(16):
            ind = abs(y - 7.5)
            x0 = int(ind * .75)                              # pointed: widest in the middle
            for x in range(x0, w - x0):
                edge = y in (0, 15) or x in (x0, w - 1 - x0)
                col = INK if edge else ("#ef7d57" if y == 1 else ("#7a2a44" if y >= 13 else "#b13e53"))
                put(x, y, col)
    # hard shadow under everything
    sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    spx = sh.load()
    for y in range(h - 1):
        for x in range(w):
            if px[x, y][3] > 0 and px[x, y + 1][3] == 0:
                spx[x, y + 1] = (0, 0, 0, 120)
    sh.alpha_composite(im)
    save(sh, name)


def make_key(name, ramp):
    w, h = 18, 15
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    hi, mid, lo, dk = [rgb(x) for x in ramp]
    for y in range(h):
        for x in range(w):
            d = rim_depth(x, y, w, h, 1)
            if d < 0:
                continue
            if d == 0: col = rgb(INK)
            elif d == 1: col = lo if (y < h - 3) else dk
            elif y >= h - 4: col = rgb("#0b0c18")
            else: col = rgb("#171a30")
            px[x, y] = col
    save(im, name)


def make_dither(name):
    im = Image.new("RGBA", (2, 2), (255, 255, 255, 0))
    im.putpixel((0, 0), (255, 255, 255, 255))
    im.putpixel((1, 1), (255, 255, 255, 255))
    save(im, name)


def main():
    for kind, k in KINDS.items():
        make_rim("ui_card_" + kind, k["frame"], inlay=k["inlay"], cap=k["cap"], studs=k["stud"], pin=k["pin"],
                 band=5, cap_size=12 if kind == "rare" else (8 if kind == "common" else 10))
        make_medallion("ui_medal_%s_l" % kind, k, 36, 40, 50)
        make_medallion("ui_medal_%s_s" % kind, k, 24, 27, 35)
        make_gear("ui_gear_%s_l" % kind, k["gear"], 45, 41, 39.5, 12)
        make_gear("ui_gear_%s_s" % kind, k["gear"], 31, 28, 26.5, 10)
        make_key("ui_key_" + kind, k["frame"])
        if kind != "common":
            make_tag("ui_tag_" + kind, kind)
    make_sel("ui_card_sel")
    make_rim("ui_panel", BRASS, cap=BRASS, studs=STEEL, size=48, margin=0, band=4, cut=2, fill="#1b2147", cap_size=11)
    make_gear("ui_title_gear", BRASS, 6, 4, 1.5, 8, frames=1, size=16, hub=3)
    make_dither("ui_dither")
    print("wrote", len(os.listdir(OUT)), "files to", os.path.normpath(OUT))


if __name__ == "__main__":
    sys.exit(main())
