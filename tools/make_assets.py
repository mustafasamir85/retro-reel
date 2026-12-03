#!/usr/bin/env python3
"""Generate all Retro Reel pixel-art assets with PIL. Run: python3 tools/make_assets.py"""
import os, math, random
from PIL import Image, ImageDraw

random.seed(42)
OUT = os.path.join(os.path.dirname(__file__), "..", "assets")
os.makedirs(OUT, exist_ok=True)

# Palette — teal/amber temple
TEAL_D = (16, 42, 48, 255); TEAL = (28, 84, 92, 255); TEAL_L = (64, 160, 166, 255)
STONE_D = (58, 52, 44, 255); STONE = (112, 100, 80, 255); STONE_L = (168, 152, 120, 255)
MOSS = (84, 140, 72, 255); AMBER = (240, 170, 60, 255); AMBER_D = (180, 110, 40, 255)
SKIN = (242, 200, 160, 255); SCARF = (245, 140, 40, 255); HOOD = (36, 110, 118, 255)
BROWN = (96, 64, 38, 255); DARK = (24, 22, 26, 255); WHITE = (245, 245, 240, 255)
CYAN_GLOW = (120, 230, 255, 255); GOLD = (255, 210, 80, 255); RED = (200, 70, 60, 255)

def save(img, name):
    img.save(os.path.join(OUT, name)); print("wrote", name, img.size)

def px(d, x, y, c): d.point((x, y), fill=c)
def rect(d, x0, y0, x1, y1, c): d.rectangle([x0, y0, x1, y1], fill=c)

# ---------- HERO sprite sheet: 8 frames of 32x40 ----------
def draw_hero(d, ox, pose):
    # legs
    if pose == "idle":
        rect(d, ox+11, 30, ox+14, 38, BROWN); rect(d, ox+18, 30, ox+21, 38, BROWN)
        rect(d, ox+10, 38, ox+15, 39, DARK); rect(d, ox+17, 38, ox+22, 39, DARK)
    elif pose == "run1":
        rect(d, ox+9, 30, ox+13, 36, BROWN); rect(d, ox+19, 30, ox+23, 34, BROWN)
        rect(d, ox+8, 36, ox+13, 37, DARK); rect(d, ox+20, 34, ox+25, 35, DARK)
    elif pose == "run2":
        rect(d, ox+13, 30, ox+16, 38, BROWN); rect(d, ox+17, 29, ox+20, 35, BROWN)
        rect(d, ox+12, 38, ox+17, 39, DARK); rect(d, ox+18, 35, ox+23, 36, DARK)
    elif pose == "jump":
        rect(d, ox+10, 29, ox+14, 35, BROWN); rect(d, ox+18, 28, ox+22, 33, BROWN)
        rect(d, ox+9, 35, ox+14, 36, DARK); rect(d, ox+19, 33, ox+24, 34, DARK)
    elif pose == "fall":
        rect(d, ox+10, 30, ox+14, 37, BROWN); rect(d, ox+18, 30, ox+22, 36, BROWN)
        rect(d, ox+9, 37, ox+14, 38, DARK); rect(d, ox+17, 36, ox+22, 37, DARK)
    # backpack
    rect(d, ox+5, 16, ox+10, 27, BROWN); rect(d, ox+6, 14, ox+9, 16, AMBER_D)
    # torso (hoodie teal)
    rect(d, ox+11, 15, ox+21, 30, HOOD); rect(d, ox+11, 15, ox+21, 17, TEAL_L)
    rect(d, ox+11, 27, ox+21, 28, TEAL_D)
    # scarf flowing
    rect(d, ox+11, 13, ox+21, 15, SCARF)
    if pose in ("run1", "run2", "jump"):
        rect(d, ox+3, 13, ox+11, 15, SCARF); rect(d, ox+1, 15, ox+6, 17, SCARF)
    else:
        rect(d, ox+6, 13, ox+11, 15, SCARF)
    # head + hood
    rect(d, ox+11, 3, ox+21, 13, HOOD); rect(d, ox+12, 2, ox+20, 3, HOOD)
    rect(d, ox+13, 6, ox+20, 12, SKIN)
    px(d, ox+18, 8, DARK); px(d, ox+19, 8, DARK)  # eye
    rect(d, ox+13, 5, ox+20, 6, (60, 40, 30, 255))  # hair fringe
    # arm + remote (front hand)
    rect(d, ox+21, 17, ox+24, 22, HOOD); rect(d, ox+23, 20, ox+25, 22, SKIN)
    rect(d, ox+24, 15, ox+28, 21, DARK); rect(d, ox+25, 16, ox+27, 18, CYAN_GLOW)
    px(d, ox+25, 19, AMBER); px(d, ox+27, 19, RED); px(d, ox+26, 20, TEAL_L)
    d.line([(ox+27, 15), (ox+29, 11)], fill=DARK)  # antenna
    px(d, ox+29, 11, CYAN_GLOW)

hero = Image.new("RGBA", (32*8, 40), (0, 0, 0, 0)); hd = ImageDraw.Draw(hero)
for i, pose in enumerate(["idle", "idle", "run1", "run2", "run1", "run2", "jump", "fall"]):
    draw_hero(hd, i*32, pose)
save(hero, "hero.png")

# ---------- TILESET atlas: 4 tiles of 16x16 ----------
tiles = Image.new("RGBA", (64, 16), (0, 0, 0, 0)); td = ImageDraw.Draw(tiles)
def stone_tile(ox, top=False, dark=False):
    base = STONE_D if dark else STONE
    rect(td, ox, 0, ox+15, 15, base)
    rect(td, ox, 0, ox+15, 2, STONE_L if not dark else STONE)
    rect(td, ox, 14, ox+15, 15, STONE_D)
    td.line([(ox, 7), (ox+15, 7)], fill=STONE_D); td.line([(ox+7, 0), (ox+7, 7)], fill=STONE_D)
    td.line([(ox+3, 8), (ox+3, 15)], fill=STONE_D); td.line([(ox+11, 8), (ox+11, 15)], fill=STONE_D)
    for _ in range(5):
        px(td, ox+random.randint(1, 14), random.randint(1, 14), STONE_L)
    if top:
        rect(td, ox, 0, ox+15, 3, MOSS)
        for x in range(ox, ox+16, 3): px(td, x, 4, MOSS)
stone_tile(0, top=True); stone_tile(16); stone_tile(32, dark=True)
# carved deco tile
stone_tile(48); td.ellipse([52, 4, 59, 11], outline=AMBER_D); px(td, 55, 7, AMBER); px(td, 56, 7, AMBER)
save(tiles, "tiles.png")

# ---------- Platform 64x16 ----------
plat = Image.new("RGBA", (64, 16), (0, 0, 0, 0)); pd = ImageDraw.Draw(plat)
rect(pd, 0, 0, 63, 15, STONE); rect(pd, 0, 0, 63, 3, STONE_L); rect(pd, 0, 12, 63, 15, STONE_D)
for x in range(0, 64, 16): pd.line([(x, 0), (x, 15)], fill=STONE_D)
rect(pd, 0, 0, 63, 1, MOSS)
for _ in range(10): px(pd, random.randint(1, 62), random.randint(4, 11), STONE_L)
pd.polygon([(28, 6), (35, 6), (31, 11)], fill=AMBER_D)  # rune
save(plat, "platform.png")

# ---------- Spikes 16x16 ----------
sp = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); sd = ImageDraw.Draw(sp)
for i in range(4):
    x = i*4; sd.polygon([(x, 15), (x+2, 3), (x+4, 15)], fill=(190, 195, 200, 255))
    px(sd, x+2, 5, WHITE)
save(sp, "spikes.png")

# ---------- Torch 12x20 ----------
to = Image.new("RGBA", (12, 20), (0, 0, 0, 0)); tod = ImageDraw.Draw(to)
rect(tod, 5, 9, 7, 19, BROWN); rect(tod, 4, 8, 8, 10, DARK)
tod.ellipse([2, 0, 10, 9], fill=AMBER); tod.ellipse([4, 3, 8, 8], fill=GOLD); px(tod, 6, 5, WHITE)
save(to, "torch.png")

# ---------- Arrow 16x4 ----------
ar = Image.new("RGBA", (16, 4), (0, 0, 0, 0)); ard = ImageDraw.Draw(ar)
rect(ard, 0, 1, 11, 2, BROWN); ard.polygon([(11, 0), (15, 1), (11, 3)], fill=(200, 205, 210, 255))
rect(ard, 0, 0, 2, 3, RED)
save(ar, "arrow.png")

# ---------- Arrow trap block 16x16 ----------
tr = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); trd = ImageDraw.Draw(tr)
rect(trd, 0, 0, 15, 15, STONE_D); rect(trd, 1, 1, 14, 14, STONE)
trd.ellipse([5, 5, 10, 10], fill=DARK); px(trd, 7, 7, RED); px(trd, 8, 7, RED)
save(tr, "trap.png")

# ---------- Sticker 16x16 (golden phoenix star) ----------
st = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); std = ImageDraw.Draw(st)
std.ellipse([1, 1, 14, 14], fill=WHITE); std.ellipse([2, 2, 13, 13], fill=GOLD)
std.polygon([(8, 3), (10, 7), (14, 7), (11, 9), (12, 13), (8, 10), (4, 13), (5, 9), (2, 7), (6, 7)], fill=AMBER_D)
save(st, "sticker.png")

# ---------- Checkpoint tape station 24x32 ----------
cp = Image.new("RGBA", (24, 32), (0, 0, 0, 0)); cpd = ImageDraw.Draw(cp)
rect(cpd, 2, 4, 21, 27, DARK); rect(cpd, 4, 6, 19, 16, TEAL_D)
cpd.ellipse([5, 8, 10, 13], outline=WHITE); cpd.ellipse([13, 8, 18, 13], outline=WHITE)
rect(cpd, 4, 19, 19, 21, TEAL_L); px(cpd, 6, 24, RED); px(cpd, 9, 24, AMBER); px(cpd, 12, 24, CYAN_GLOW)
rect(cpd, 10, 27, 13, 31, STONE_D)
save(cp, "checkpoint.png")

# ---------- Statue boss body 96x128, arm 96x28, core 20x20 ----------
bo = Image.new("RGBA", (96, 128), (0, 0, 0, 0)); bd = ImageDraw.Draw(bo)
rect(bd, 28, 20, 68, 120, STONE); rect(bd, 28, 20, 68, 26, STONE_L)
rect(bd, 20, 0, 76, 22, STONE)  # head block
rect(bd, 20, 0, 76, 4, STONE_L)
bd.ellipse([34, 8, 42, 14], fill=RED); bd.ellipse([54, 8, 62, 14], fill=RED)  # eyes
rect(bd, 42, 16, 54, 19, STONE_D)  # mouth
rect(bd, 16, 24, 28, 60, STONE_D); rect(bd, 68, 24, 80, 60, STONE_D)  # shoulders
for y in range(34, 118, 14): bd.line([(28, y), (68, y)], fill=STONE_D)
for _ in range(40): px(bd, random.randint(22, 74), random.randint(2, 124), STONE_L)
for _ in range(8): px(bd, random.randint(24, 72), random.randint(24, 60), MOSS)
rect(bd, 24, 118, 72, 127, STONE_D)  # base
save(bo, "statue.png")

arm = Image.new("RGBA", (96, 28), (0, 0, 0, 0)); ad = ImageDraw.Draw(arm)
rect(ad, 0, 8, 78, 20, STONE); rect(ad, 0, 8, 78, 11, STONE_L); rect(ad, 0, 17, 78, 20, STONE_D)
rect(ad, 78, 4, 95, 24, STONE); rect(ad, 78, 4, 95, 7, STONE_L)  # fist
for x in range(80, 95, 4): ad.line([(x, 18), (x, 24)], fill=STONE_D)
for _ in range(14): px(ad, random.randint(2, 93), random.randint(6, 22), STONE_L)
save(arm, "arm.png")

core = Image.new("RGBA", (20, 20), (0, 0, 0, 0)); cd = ImageDraw.Draw(core)
cd.ellipse([2, 2, 17, 17], fill=AMBER); cd.ellipse([5, 5, 14, 14], fill=GOLD); cd.ellipse([8, 8, 11, 11], fill=WHITE)
save(core, "core.png")

# ---------- Patrol statue hazard 24x32 ----------
pa = Image.new("RGBA", (24, 32), (0, 0, 0, 0)); pad = ImageDraw.Draw(pa)
rect(pad, 4, 2, 20, 30, STONE); rect(pad, 4, 2, 20, 5, STONE_L)
pad.ellipse([8, 8, 11, 11], fill=RED); pad.ellipse([13, 8, 16, 11], fill=RED)
rect(pad, 9, 15, 15, 17, STONE_D); rect(pad, 2, 26, 22, 31, STONE_D)
save(pa, "patrol.png")

# ---------- Light texture (radial gradient) 128x128 ----------
lt = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
for y in range(128):
    for x in range(128):
        d = math.hypot(x-64, y-64) / 64.0
        a = int(255 * max(0.0, 1 - d) ** 1.6)
        lt.putpixel((x, y), (255, 255, 255, a))
save(lt, "light.png")

# ---------- Backgrounds: far (temple silhouettes) & mid (pillars), 640x360, tileable-ish ----------
def bg_layer(name, base, sil, seed, pillar_w, glow=True):
    random.seed(seed)
    img = Image.new("RGBA", (640, 360), base); d = ImageDraw.Draw(img)
    # distant ruins skyline
    x = 0
    while x < 640:
        w = random.randint(50, 120); h = random.randint(80, 200)
        rect(d, x, 360-h, x+w, 360, sil)
        rect(d, x+6, 360-h-14, x+w-6, 360-h, sil)  # stepped top
        x += w + random.randint(6, 30)
    # pillars
    for px0 in range(20, 640, pillar_w):
        rect(d, px0, 60, px0+26, 360, sil)
        rect(d, px0-4, 52, px0+30, 62, sil); rect(d, px0-4, 330, px0+30, 340, sil)
        for y in range(80, 330, 34): d.line([(px0, y), (px0+26, y)], fill=base)
    if glow:
        for _ in range(60):
            gx, gy = random.randint(0, 639), random.randint(0, 200)
            px(d, gx, gy, (140, 220, 220, 120))
    save(img, name)

bg_layer("bg_far.png", (10, 26, 32, 255), (18, 48, 56, 255), 7, 150)
bg_layer("bg_mid.png", (0, 0, 0, 0), (22, 58, 64, 200), 11, 210, glow=False)

# ---------- Touch button icons 48x48 ----------
def button(name, draw_fn):
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    d.ellipse([2, 2, 45, 45], fill=(20, 40, 46, 170), outline=(120, 220, 220, 220), width=2)
    draw_fn(d); save(img, name)
button("btn_left.png", lambda d: d.polygon([(30, 12), (16, 24), (30, 36)], fill=WHITE))
button("btn_right.png", lambda d: d.polygon([(18, 12), (32, 24), (18, 36)], fill=WHITE))
button("btn_jump.png", lambda d: d.polygon([(24, 13), (35, 30), (13, 30)], fill=GOLD))
def _rew(d):
    d.polygon([(24, 14), (13, 24), (24, 34)], fill=CYAN_GLOW); d.polygon([(36, 14), (25, 24), (36, 34)], fill=CYAN_GLOW)
button("btn_rewind.png", _rew)
def _pau(d):
    rect(d, 16, 14, 21, 34, AMBER); rect(d, 27, 14, 32, 34, AMBER)
button("btn_pause.png", _pau)

print("ALL ASSETS DONE")
