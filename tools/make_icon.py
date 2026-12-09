"""Builds the store icon candidates (512x512) from the game's own sprites. Run: python3 tools/make_icon.py"""
import math, os
from PIL import Image, ImageDraw
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A = lambda p: Image.open(os.path.join(R, 'assets', p + '.png')).convert('RGBA')
INK, NAVY, DEEP, GOLD, BRASS, DARKB, PAPER, RED, CYAN = '#1a1c2c', '#29366f', '#1d2550', '#ffcd75', '#c98a4e', '#6e4a1e', '#f4f4f4', '#b13e53', '#73eff7'
N = 64                                   # drawn at 64x64, shown 8x

def gear(d, cx, cy, r, teeth, col, hole=None, tooth=3):
    for i in range(teeth):
        a = i * 2 * math.pi / teeth
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
        d.ellipse([x - tooth, y - tooth, x + tooth, y + tooth], fill=col)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col)
    if hole: d.ellipse([cx - hole, cy - hole, cx + hole, cy + hole], fill=INK)

def outline(im, col=INK):
    a = im.split()[3].point(lambda v: 255 if v else 0)
    o = Image.new('RGBA', (im.width + 2, im.height + 2), (0, 0, 0, 0))
    solid = Image.new('RGBA', im.size, col)
    for dx, dy in [(0, 1), (2, 1), (1, 0), (1, 2)]: o.paste(solid, (dx, dy), a)
    o.paste(im, (1, 1), im); return o

def base(bg=NAVY, ring=True):
    im = Image.new('RGBA', (N, N), bg); d = ImageDraw.Draw(im)
    for y in range(N):                    # stepped vignette
        for x in range(N):
            r = math.hypot(x - N / 2 + .5, y - N / 2 + .5)
            if r > 40: d.point((x, y), INK)
            elif r > 34 and (x + y) % 2: d.point((x, y), INK)
            elif r > 30: d.point((x, y), DEEP)
    return im, d

def put(im, sp, cx, cy, k):
    sp = sp.resize((sp.width * k, sp.height * k), Image.NEAREST)
    im.alpha_composite(sp, (int(cx - sp.width / 2), int(cy - sp.height / 2)))

def save(im, name):
    im.resize((512, 512), Image.NEAREST).convert('RGB').save(os.path.join(R, 'store', name + '.png'))

hero, bow, cog, king = A('hero/c0_idle0'), A('weapons/bow2_c'), A('enemies/cog_0_0'), A('enemies/bossKing_0_0')

# A: the hunter in front of a big brass gear
im, d = base()
gear(d, 32, 32, 24, 12, DARKB, tooth=4); gear(d, 32, 32, 22, 12, BRASS, tooth=3); d.ellipse([14, 14, 50, 50], fill=GOLD); d.ellipse([17, 17, 47, 47], fill=NAVY)
for a in range(0, 360, 30):
    x, y = 32 + math.cos(math.radians(a)) * 13, 32 + math.sin(math.radians(a)) * 13; d.rectangle([x - .5, y - .5, x + .5, y + .5], fill=GOLD)
put(im, hero, 30, 33, 2); put(im, bow, 44, 37, 2); save(im, 'icon_a_hunter_gear')

# B: close-up of the hunter's face, gear teeth as the frame
im, d = base(bg=BRASS)
gear(d, 32, 32, 30, 16, DARKB, tooth=4); d.ellipse([5, 5, 59, 59], fill=GOLD); d.ellipse([8, 8, 56, 56], fill=NAVY)
head = hero.crop((0, 0, hero.width, 16)); put(im, head, 32, 36, 3); save(im, 'icon_b_face')

# C: crossbow aimed at an overheated cog
im, d = base(bg='#3b1d4a')
gear(d, 44, 22, 15, 10, DARKB, tooth=3)
put(im, A('enemies/cog_1_0'), 44, 22, 2)
put(im, hero, 20, 42, 2); b = bow.rotate(35, expand=True, resample=Image.NEAREST); put(im, b, 33, 36, 2)
for i, (x, y) in enumerate([(38, 31), (36, 33)]): d.rectangle([x, y, x + 1, y + 1], fill=PAPER if i == 0 else GOLD)
save(im, 'icon_c_duel')
print('ok')

# ---- chosen: B. Project icon + Android adaptive icon (foreground keeps to the middle 2/3) ----
os.makedirs(os.path.join(R, 'icon'), exist_ok=True)
im, d = base(bg=BRASS)
gear(d, 32, 32, 30, 16, DARKB, tooth=4); d.ellipse([5, 5, 59, 59], fill=GOLD); d.ellipse([8, 8, 56, 56], fill=NAVY)
put(im, head, 32, 36, 3)
im.resize((512, 512), Image.NEAREST).save(os.path.join(R, 'icon', 'icon.png'))
im.resize((192, 192), Image.NEAREST).save(os.path.join(R, 'icon', 'android_main_192.png'))
bgim, _ = base(bg=NAVY)
bgim.resize((432, 432), Image.NEAREST).convert('RGB').save(os.path.join(R, 'icon', 'android_adaptive_bg_432.png'))
M = 72                                    # 72x72 at 6x = 432; safe zone = middle 48
fg = Image.new('RGBA', (M, M), (0, 0, 0, 0)); d = ImageDraw.Draw(fg)
gear(d, 36, 36, 20, 14, DARKB, tooth=3); d.ellipse([18, 18, 54, 54], fill=GOLD); d.ellipse([20, 20, 52, 52], fill=NAVY)
put(fg, head, 36, 38, 2)
fg.resize((432, 432), Image.NEAREST).save(os.path.join(R, 'icon', 'android_adaptive_fg_432.png'))
