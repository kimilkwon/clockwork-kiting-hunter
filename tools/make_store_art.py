"""Store listing art: phone screenshots (1080x1920) from docs/shots and the feature graphic (1024x500). Run: python3 tools/make_store_art.py"""
import os, math
from PIL import Image, ImageDraw, ImageFont
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
P = lambda *a: os.path.join(R, *a)
for i, n in enumerate(['hunt_combat', 'hunt_boss', 'cards_portrait', 'menu', 'gear', 'train'], 1):
    im = Image.open(P('docs', 'shots', n + '.png')).convert('RGB')
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(P('store', 'screenshots', '%d_%s.png' % (i, n)))

INK, NAVY, DEEP, GOLD, BRASS, DARKB, PAPER = '#1a1c2c', '#29366f', '#1d2550', '#ffcd75', '#c98a4e', '#6e4a1e', '#f4f4f4'
W, H, K = 256, 125, 4                     # drawn small, shown 4x
im = Image.new('RGBA', (W, H), DEEP); d = ImageDraw.Draw(im)
for y in range(H):
    for x in range(W):
        if (x // 8 + y // 8) % 2 == 0 and (x + y) % 2 == 0: d.point((x, y), NAVY)
def gear(cx, cy, r, teeth, col, tooth):
    for i in range(teeth):
        a = i * 2 * math.pi / teeth; x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
        d.ellipse([x - tooth, y - tooth, x + tooth, y + tooth], fill=col)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col)
gear(200, 62, 52, 18, DARKB, 5); gear(200, 62, 49, 18, BRASS, 4); d.ellipse([158, 20, 242, 104], fill=GOLD); d.ellipse([162, 24, 238, 100], fill=NAVY)
gear(30, 118, 26, 12, DARKB, 4); gear(244, 6, 16, 10, DARKB, 3)
A = lambda p: Image.open(P('assets', p + '.png')).convert('RGBA')
def put(sp, cx, cy, k, flip=False):
    if flip: sp = sp.transpose(Image.FLIP_LEFT_RIGHT)
    sp = sp.resize((sp.width * k, sp.height * k), Image.NEAREST); im.alpha_composite(sp, (int(cx - sp.width / 2), int(cy - sp.height / 2)))
put(A('hero/c0_idle0'), 196, 62, 3); put(A('weapons/bow2_c'), 217, 68, 3)
for key, x, y in [('cog_0_0', 136, 26), ('tin_0_0', 140, 100), ('cog_1_0', 132, 62)]: put(A('enemies/' + key), x, y, 2, True)
big = im.resize((W * K, H * K), Image.NEAREST); d2 = ImageDraw.Draw(big)
f1 = ImageFont.truetype(P('fonts', 'Galmuri11.ttf'), 96); f2 = ImageFont.truetype(P('fonts', 'Galmuri11.ttf'), 36)
for dx, dy, c in [(6, 6, INK), (0, 0, GOLD)]: d2.text((60 + dx, 150 + dy), '태엽 헌터', font=f1, fill=c)
for dx, dy, c in [(3, 3, INK), (0, 0, PAPER)]: d2.text((64 + dx, 270 + dy), '도트 자동 사냥 · 카이팅', font=f2, fill=c)
big.convert('RGB').save(P('store', 'feature_graphic_1024x500.png'))
print('ok')
