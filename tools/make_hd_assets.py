#!/usr/bin/env python3
"""Retro Reel HD graphics pipeline.

Processes the approved round-2 art samples + generated sprite sources
(assets_src/*.webp) into game-ready HD pixel sprites in assets/.

Sources (binaries, ship in the zip — cannot snapshot-push to GitHub):
  src_hero2.webp   approved hero animation sheet (run/jump/fall/land/rewind/pause)
  src_hero1.webp   round-1 hero sheet (idle pose)
  src_scene.webp   approved target gameplay scene  -> bg_far
  src_temple.webp  round-1 temple environment      -> bg_mid
  src_boss.webp    generated boss body/arm/crystal on magenta
  src_props.webp   generated props sheet on magenta
  src_tiles.webp   generated tileset sheet on magenta
  src_decor.webp   generated decor sheet on magenta
  src_platform.webp generated side-view platform on magenta

Run: python3 tools/make_hd_assets.py
"""
import os, math
from collections import deque
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance

ROOT = os.path.join(os.path.dirname(__file__), "..")
SRC = os.path.join(ROOT, "assets_src")
OUT = os.path.join(ROOT, "assets")
os.makedirs(OUT, exist_ok=True)

# ---------------------------------------------------------------- helpers
def load(name):
    p = os.path.join(SRC, name)
    if not os.path.exists(p):
        raise SystemExit(f"missing source {p} — sources ship in the project zip (assets_src/)")
    return Image.open(p).convert("RGB")

def key_out(img, bg, soft=35.0, hard=25.0, despill="magenta"):
    """Chroma-key a solid background color to alpha with soft edges + despill."""
    a = np.array(img).astype(np.int32)
    bgv = np.array(bg, dtype=np.int32)
    dist = np.abs(a - bgv).sum(axis=2).astype(np.float32)
    alpha = np.clip((dist - hard) / soft, 0.0, 1.0) * 255.0
    rgb = a.copy()
    if despill == "magenta":
        # remove magenta fringe: where r,b both exceed g, pull them toward g
        spill = np.minimum(rgb[:, :, 0], rgb[:, :, 2]) - rgb[:, :, 1]
        m = spill > 0
        adj = np.where(m, (spill * 0.75).astype(np.int32), 0)
        rgb[:, :, 0] -= adj
        rgb[:, :, 2] -= adj
    elif despill == "teal":
        # bg is dark teal; only despill near-edge pixels (low alpha)
        edge = (alpha > 0) & (alpha < 250)
        rgb[:, :, 1] = np.where(edge, np.minimum(rgb[:, :, 1], rgb[:, :, 0] + 60), rgb[:, :, 1])
        rgb[:, :, 2] = np.where(edge, np.minimum(rgb[:, :, 2], rgb[:, :, 0] + 70), rgb[:, :, 2])
    out = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), alpha.astype(np.uint8)])
    return Image.fromarray(out, "RGBA")

def components(rgba, min_area=3000, row_h=200):
    """Connected components of alpha>40, returned as bboxes sorted row-major."""
    alpha = np.array(rgba)[:, :, 3]
    mask = alpha > 40
    step = 3
    m = mask[::step, ::step]
    H, W = m.shape
    seen = np.zeros_like(m)
    boxes = []
    for y in range(H):
        for x in range(W):
            if m[y, x] and not seen[y, x]:
                q = deque([(y, x)]); seen[y, x] = True
                x0 = x1 = x; y0 = y1 = y; n = 0
                while q:
                    cy, cx = q.popleft(); n += 1
                    x0 = min(x0, cx); x1 = max(x1, cx); y0 = min(y0, cy); y1 = max(y1, cy)
                    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < H and 0 <= nx < W and m[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True; q.append((ny, nx))
                if n * step * step >= min_area:
                    boxes.append((x0 * step, y0 * step, x1 * step + step, y1 * step + step))
    # sort by component CENTER row (flames/sparkles start above their grid row)
    boxes.sort(key=lambda b: (((b[1] + b[3]) // 2) // row_h, b[0]))
    return boxes

def crop_box(rgba, box, pad=6):
    x0, y0, x1, y1 = box
    x0 = max(0, x0 - pad); y0 = max(0, y0 - pad)
    x1 = min(rgba.width, x1 + pad); y1 = min(rgba.height, y1 + pad)
    return rgba.crop((x0, y0, x1, y1))

def pixelate(img, size):
    """Resize to exact size with HD-pixel feel: lanczos downscale + palette quantize."""
    if img.size != size:
        img = img.resize(size, Image.LANCZOS)
    rgb = img.convert("RGB").quantize(colors=96, method=Image.MEDIANCUT).convert("RGB")
    out = rgb.convert("RGBA")
    out.putalpha(img.split()[3])
    return out

def fit(img, w=None, h=None):
    """Resize preserving aspect to fit width or height."""
    if w and not h:
        h = max(1, round(img.height * w / img.width))
    elif h and not w:
        w = max(1, round(img.width * h / img.height))
    return pixelate(img, (w, h))

def erode_alpha(img, px=1):
    """Shrink alpha by px to remove chroma fringe on glow sprites."""
    a = img.split()[3]
    for _ in range(px):
        a = a.filter(ImageFilter.MinFilter(3))
    out = img.copy(); out.putalpha(a)
    return out

def save(img, name):
    img.save(os.path.join(OUT, name))
    print("wrote", name, img.size)

def paste_center(canvas, img, cx, cy):
    canvas.alpha_composite(img, (int(cx - img.width / 2), int(cy - img.height / 2)))

# ---------------------------------------------------------------- HERO
# Frame canvas 64x60, feet anchored at y=58, body center x=32.
FRAME_W, FRAME_H, FEET_Y, CENTER_X = 64, 60, 58, 32
TARGET_H = 48.0  # standing hero height in game px

def hero_frame(crop_rgba, scale):
    w = max(1, round(crop_rgba.width * scale)); h = max(1, round(crop_rgba.height * scale))
    small = pixelate(crop_rgba, (w, h))
    a = np.array(small)[:, :, 3].astype(np.float64)
    # feet row: bottom row where cumulative alpha mass from bottom reaches 4%
    rows = a.sum(axis=1); total = rows.sum()
    cum = 0.0; feet = h - 1
    for y in range(h - 1, -1, -1):
        cum += rows[y]
        if cum >= total * 0.04:
            feet = y; break
    # anchor x: alpha centroid of bottom 35% rows (legs)
    band = a[int(h * 0.65):, :]
    xs = np.arange(w)
    cx = float((band.sum(axis=0) * xs).sum() / max(1.0, band.sum()))
    canvas = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
    canvas.alpha_composite(small, (int(round(CENTER_X - cx)), int(round(FEET_Y - feet))))
    return canvas

hero2 = key_out(load("src_hero2.webp"), (0, 59, 77), soft=40, hard=30, despill="teal")
boxes2 = components(hero2, min_area=8000, row_h=200)
assert len(boxes2) == 11, f"hero2 components: {len(boxes2)}"
run_boxes = boxes2[0:5] + [boxes2[5]]          # top row 5 + bottom-left
jump_b, fall_b, land_b, rewind_b, pause_b = boxes2[6], boxes2[7], boxes2[8], boxes2[9], boxes2[10]
scale2 = TARGET_H / 460.0                        # standing-height estimate for sheet 2
frames = []
# idle from sheet 1 (leftmost pose)
hero1 = key_out(load("src_hero1.webp"), (2, 70, 86), soft=40, hard=30, despill="teal")
idle_crop = crop_box(hero1, (40, 200, 360, 944), pad=10)
frames.append(hero_frame(idle_crop, TARGET_H / 744.0))
for b in run_boxes:
    frames.append(hero_frame(crop_box(hero2, b), scale2))
for b in (jump_b, fall_b, land_b, rewind_b, pause_b):
    frames.append(hero_frame(crop_box(hero2, b), scale2))
sheet = Image.new("RGBA", (FRAME_W * len(frames), FRAME_H), (0, 0, 0, 0))
for i, f in enumerate(frames):
    sheet.alpha_composite(f, (i * FRAME_W, 0))
save(sheet, "hero_hd.png")
print("hero frames: idle, run x6, jump, fall, land, rewind, pause =", len(frames))

# ---------------------------------------------------------------- BOSS
boss = key_out(load("src_boss.webp"), (255, 0, 255), soft=60, hard=40)
bboxes = components(boss, min_area=8000, row_h=2000)  # single row: sort by x
assert len(bboxes) >= 3, f"boss components: {len(bboxes)}"
body = crop_box(boss, bboxes[0]); arm = crop_box(boss, bboxes[1]); crystal = crop_box(boss, bboxes[2])
# tighten crystal: keep only the gem (drop surrounding sparkles)
sub = components(crystal, min_area=1500, row_h=2000)
if sub:
    crystal = crop_box(crystal, sub[0], pad=2)
body_s = fit(body, h=128)
statue = Image.new("RGBA", (96, 128), (0, 0, 0, 0))
paste_center(statue, body_s, 48, 64)
save(statue, "statue.png")
# detect chest socket (darkest blob in chest band) for core alignment
arr = np.array(statue).astype(np.int32)
lum = arr[:, :, 0] + arr[:, :, 1] + arr[:, :, 2]
band = lum[56:96, 30:66]
sy, sx = np.unravel_index(np.argmin(band), band.shape)
print(f"statue socket approx at canvas ({sx + 30}, {sy + 56})")
arm_s = fit(arm, w=96)
arm_canvas = Image.new("RGBA", (96, 36), (0, 0, 0, 0))
paste_center(arm_canvas, arm_s, 48, 18)
save(arm_canvas, "arm.png")
save(erode_alpha(fit(crystal, h=34), 1), "core.png")

# ---------------------------------------------------------------- PROPS
props = key_out(load("src_props.webp"), (255, 0, 255), soft=60, hard=40)
pboxes = components(props, min_area=5000, row_h=430)
assert len(pboxes) >= 9, f"props components: {len(pboxes)}"
# row-major: platform, spikes, trap / torch, checkpoint, sticker / patrol, arrow, crystal
spikes_c = crop_box(props, pboxes[1]); trap_c = crop_box(props, pboxes[2])
torch_c = crop_box(props, pboxes[3]); check_c = crop_box(props, pboxes[4])
sticker_c = crop_box(props, pboxes[5]); patrol_c = crop_box(props, pboxes[6])
arrow_c = crop_box(props, pboxes[7]); pcrystal_c = crop_box(props, pboxes[8])
# spikes: center crop with 3 crystal spikes -> 16x16
sw = spikes_c.width
spikes_mid = spikes_c.crop((int(sw * 0.30), 0, int(sw * 0.72), spikes_c.height))
save(pixelate(spikes_mid, (16, 16)), "spikes.png")
# trap: square crop around the eye (center ~ (0.5, 0.42))
tw, th = trap_c.size; side = int(min(tw, th) * 0.60)
cx, cy = int(tw * 0.50), int(th * 0.42)
trap_sq = trap_c.crop((cx - side // 2, cy - side // 2, cx + side // 2, cy + side // 2))
save(pixelate(trap_sq, (16, 16)), "trap.png")
save(fit(torch_c, h=28), "torch.png")
save(fit(check_c, h=32), "checkpoint.png")
save(fit(sticker_c, h=20), "sticker.png")
save(fit(patrol_c, h=32), "patrol.png")
save(fit(arrow_c, w=20), "arrow.png")
save(erode_alpha(fit(pcrystal_c, h=24), 1), "crystal.png")

# platform (side view)
plat = key_out(load("src_platform.webp"), (255, 0, 255), soft=60, hard=40)
plboxes = components(plat, min_area=8000, row_h=400)
plat_c = crop_box(plat, plboxes[0])
save(fit(plat_c, w=64), "platform.png")

# ---------------------------------------------------------------- TILES
tiles_img = key_out(load("src_tiles.webp"), (255, 0, 255), soft=60, hard=40)
tboxes = components(tiles_img, min_area=20000, row_h=400)
assert len(tboxes) >= 4, f"tile components: {len(tboxes)}"
tiles_out = Image.new("RGBA", (64, 16), (0, 0, 0, 0))
for i, b in enumerate(tboxes[:4]):
    t = crop_box(tiles_img, b, pad=2)
    if i == 0:      # mossy top: upper band (moss + first brick rows)
        t = t.crop((0, 0, t.width, int(t.height * 0.42)))
    elif i == 3:    # deco: emblem center
        s = int(min(t.size) * 0.52); cx, cy = t.width // 2, int(t.height * 0.52)
        t = t.crop((cx - s // 2, cy - s // 2, cx + s // 2, cy + s // 2))
    else:           # plain / dark: middle band (2 brick rows)
        t = t.crop((0, int(t.height * 0.30), t.width, int(t.height * 0.72)))
    tiles_out.alpha_composite(pixelate(t, (16, 16)), (i * 16, 0))

# Tiles must be fully opaque and edge-matched: chroma-key erosion left
# transparent pixels at cell borders (visible seams between tiles).
# Fill transparency from the nearest opaque pixel, then average the
# left/right edge columns (and top/bottom for the self-stacking tile)
# so neighbouring cells meet without a seam line.
def _seal_tile(cell, wrap_v=False):
    px = cell.load()
    # multi-source fill: repeat dilation until no transparent pixel remains
    for _ in range(16):
        holes = [(x, y) for x in range(16) for y in range(16) if px[x, y][3] < 255]
        if not holes:
            break
        for x, y in holes:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < 16 and 0 <= ny < 16 and px[nx, ny][3] == 255:
                    px[x, y] = px[nx, ny]
                    break
    for y in range(16):
        a, b = px[0, y], px[15, y]
        c = tuple((a[i] + b[i]) // 2 for i in range(3)) + (255,)
        px[0, y] = c
        px[15, y] = c
    if wrap_v:
        for x in range(16):
            a, b = px[x, 0], px[x, 15]
            c = tuple((a[i] + b[i]) // 2 for i in range(3)) + (255,)
            px[x, 0] = c
            px[x, 15] = c
    return cell

for i in range(4):
    cell = _seal_tile(tiles_out.crop((i * 16, 0, i * 16 + 16, 16)), wrap_v=(i == 2))
    tiles_out.paste(cell, (i * 16, 0))
# brighten top edge of surface tile so floors read clearly
d = ImageDraw.Draw(tiles_out)
d.line([(0, 0), (15, 0)], fill=(190, 220, 170, 255))
save(tiles_out, "tiles.png")

# ---------------------------------------------------------------- DECOR
decor = key_out(load("src_decor.webp"), (255, 0, 255), soft=60, hard=40)
dboxes = components(decor, min_area=5000, row_h=430)
assert len(dboxes) >= 6, f"decor components: {len(dboxes)}"
# row-major: pillar, stump, vines / rubble, arch, brazier
save(fit(crop_box(decor, dboxes[0]), h=150), "decor_pillar.png")
save(fit(crop_box(decor, dboxes[1]), h=72), "decor_stump.png")
save(fit(crop_box(decor, dboxes[2]), h=72), "decor_vines.png")
save(fit(crop_box(decor, dboxes[3]), w=64), "decor_rubble.png")
save(fit(crop_box(decor, dboxes[4]), w=96), "decor_arch.png")
save(fit(crop_box(decor, dboxes[5]), h=40), "decor_brazier.png")

# ---------------------------------------------------------------- BACKGROUNDS
def bg_from(name, darken=1.0, alpha_top=255, alpha_bottom=255):
    img = load(name)
    # center-crop to 16:9
    th = int(img.width * 9 / 16)
    y0 = (img.height - th) // 2
    img = img.crop((0, y0, img.width, y0 + th)).resize((640, 360), Image.LANCZOS)
    img = img.resize((320, 180), Image.NEAREST).resize((640, 360), Image.NEAREST)  # chunky pixels
    img = ImageEnhance.Brightness(img).enhance(darken)
    img = img.convert("RGBA")
    if alpha_top != 255 or alpha_bottom != 255:
        a = np.linspace(alpha_top, alpha_bottom, 360).astype(np.uint8)
        alpha = np.repeat(a[:, None], 640, axis=1)
        # fade only the bottom 130px toward alpha_bottom
        fade = np.ones(360)
        fade[230:] = np.linspace(1.0, alpha_bottom / 255.0, 130)
        alpha = (np.repeat(fade[:, None], 640, axis=1) * 255).astype(np.uint8)
        img.putalpha(Image.fromarray(alpha))
    return img

save(bg_from("src_scene.webp", darken=0.82), "bg_far.png")
save(bg_from("src_temple.webp", darken=0.92, alpha_bottom=0), "bg_mid.png")

# foreground silhouettes: darkened pillar/vines at frame edges
near = Image.new("RGBA", (640, 360), (0, 0, 0, 0))
pillar = Image.open(os.path.join(OUT, "decor_pillar.png"))
vines = Image.open(os.path.join(OUT, "decor_vines.png"))
def silhouette(img, factor=0.16):
    a = np.array(img).astype(np.float32)
    a[:, :, 0] *= factor * 0.7; a[:, :, 1] *= factor; a[:, :, 2] *= factor * 1.25
    a[:, :, 3] *= 0.72  # softer foreground so it frames rather than blocks
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
p_big = pillar.resize((110, 412), Image.NEAREST)
near.alpha_composite(silhouette(p_big), (-38, -30))
near.alpha_composite(silhouette(p_big), (640 - 72, -30))
v_big = vines.resize((150, 150), Image.NEAREST)
near.alpha_composite(silhouette(v_big, 0.20), (-20, -55))
near.alpha_composite(silhouette(v_big, 0.20), (520, -55))
save(near, "bg_near.png")

# ---------------------------------------------------------------- FX textures (procedural, small)
# god-ray wedge (additive)
ray = Image.new("RGBA", (96, 256), (0, 0, 0, 0))
ra = np.zeros((256, 96), dtype=np.float32)
for y in range(256):
    for x in range(96):
        gx = math.exp(-((x - 48) / 26.0) ** 2)
        gy = (1 - y / 256.0) ** 1.4
        ra[y, x] = gx * gy
ray.putalpha(Image.fromarray((ra * 255).astype(np.uint8)))
ray_rgb = Image.new("RGBA", (96, 256), (255, 226, 170, 255))
ray_rgb.putalpha(ray.split()[3])
save(ray_rgb, "ray.png")
# dust dot
dust = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
dd = ImageDraw.Draw(dust)
dd.ellipse([1, 1, 6, 6], fill=(220, 235, 230, 160)); dd.ellipse([3, 3, 4, 4], fill=(255, 255, 255, 220))
save(dust, "dust.png")
# sparkle star
spark = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
sd = ImageDraw.Draw(spark)
sd.polygon([(8, 0), (10, 6), (16, 8), (10, 10), (8, 16), (6, 10), (0, 8), (6, 6)], fill=(255, 230, 150, 255))
sd.ellipse([6, 6, 9, 9], fill=(255, 255, 255, 255))
save(spark, "spark.png")
# blob shadow
shadow = Image.new("RGBA", (28, 10), (0, 0, 0, 0))
sa = np.zeros((10, 28), dtype=np.float32)
for y in range(10):
    for x in range(28):
        d = math.hypot((x - 14) / 14.0, (y - 5) / 5.0)
        sa[y, x] = max(0.0, 1 - d) ** 1.5
shadow.putalpha(Image.fromarray((sa * 200).astype(np.uint8)))
save(shadow, "shadow.png")
# smoother light texture 256
lt = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
la = np.zeros((256, 256), dtype=np.float32)
for y in range(256):
    for x in range(256):
        d = math.hypot(x - 128, y - 128) / 128.0
        la[y, x] = max(0.0, 1 - d) ** 1.7
lt.putalpha(Image.fromarray((la * 255).astype(np.uint8)))
save(lt, "light.png")

# Touch-button ring frame: light UI ring so buttons read as interface,
# not scene objects (56x56, ring radius 25 around the 48px button art).
ring = Image.new("RGBA", (56, 56), (0, 0, 0, 0))
rd = ImageDraw.Draw(ring)
rd.ellipse([2, 2, 53, 53], outline=(150, 220, 240, 90), width=5)
rd.ellipse([4, 4, 51, 51], outline=(205, 242, 255, 255), width=2)
save(ring, "btn_ring.png")

print("ALL HD ASSETS DONE")
