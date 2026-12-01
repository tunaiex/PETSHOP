# Dükkân pislik dokuları (PIL + numpy, prosedürel):
#  - ayak_izi_*.png      : çamurlu ayakkabı izi (taban dişleri, kırık kenar, topuk daha koyu) + normal
#  - camur_lekesi_*.png  : sıçramış çamur damlaları
#  - su_birikintisi_*.png: düzensiz su birikintisi (yumuşak kenar) + dalgacık normali
#  - mama_kirintisi_*.png: mama tozu ve kırıntıları
#  - kibble.png          : mama tanesi yüzeyi (Blender modeli kullanır)
# Çalıştırma: python3 tools/doku_kir.py
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import math, os, random
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures", "kir")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)
random.seed(7)


def noise(w, h, scale, octaves=4):
    out = np.zeros((h, w), np.float32)
    amp = 1.0
    tot = 0.0
    for o in range(octaves):
        s = max(2, int(scale / (2 ** o)))
        small = rng.random((h // s + 2, w // s + 2)).astype(np.float32)
        im = Image.fromarray((small * 255).astype(np.uint8)).resize((w + 2 * s, h + 2 * s), Image.BICUBIC)
        out += np.asarray(im, np.float32)[:h, :w] / 255.0 * amp
        tot += amp
        amp *= 0.5
    return out / tot


def normal_from_height(hgt, strength=4.0):
    gy, gx = np.gradient(hgt.astype(np.float32))
    nx = -gx * strength
    ny = gy * strength       # Godot: OpenGL normal (Y yukarı)
    nz = np.ones_like(nx)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / l, ny / l, nz / l], -1)
    return Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB")


def save(name, rgba, normal=None):
    Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, name + "_color.png"))
    if normal is not None:
        normal.save(os.path.join(OUT, name + "_normal.png"))


# ------------------------------------------------------------- ayakkabı izi (sol ayak, uzun eksen dikey)
W, H = 256, 512
sole = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(sole)
# ön taban: yuvarlak geniş, bel kısmı dar, topuk ayrı
fore = [(128 + 92 * math.cos(a) * (1.0 if math.sin(a) < 0 else 0.92) + (-10 if math.cos(a) < 0 else 6),
         150 + 135 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 64)]
d.polygon(fore, fill=255)
d.polygon([(70, 250), (180, 250), (165, 330), (88, 330)], fill=255)          # bel
d.ellipse((70, 330, 182, 480), fill=255)                                    # topuk
sole = sole.filter(ImageFilter.GaussianBlur(2))
s = np.asarray(sole, np.float32) / 255.0
yy, xx = np.mgrid[0:H, 0:W]
# taban dişleri: zikzak (chevron) çizgiler + topukta yatay bloklar
chev = np.abs(((yy + np.abs(xx - 128) * 0.55 + noise(W, H, 12, 2) * 6) % 22) - 11) / 11.0
dots = (np.sin(xx * 0.42) * np.sin(yy * 0.42 + (xx // 15) * 1.3) > -0.35).astype(np.float32)
tread = np.where(yy < 330, (chev > 0.2).astype(np.float32), dots)
tread = np.clip(tread * (0.75 + 0.5 * noise(W, H, 6, 2)), 0, 1)
n1 = noise(W, H, 40)
n2 = noise(W, H, 10, 3)
heel = np.clip((yy - 120) / 380.0, 0, 1)                    # topukta çamur daha yoğun
mud = s * (0.25 + 0.75 * tread) * np.clip(0.45 + heel * 0.6 + (n1 - 0.5) * 1.2, 0, 1)
mud *= (n2 > 0.32 - heel * 0.15).astype(np.float32) * 0.85 + 0.15   # kopuk, eksik basmış yerler
alpha = np.clip(mud * 1.4, 0, 1)
alpha = np.asarray(Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8)), np.float32) / 255.0
col = np.zeros((H, W, 4), np.uint8)
dark = np.array([38, 25, 14], np.float32)
light = np.array([78, 55, 32], np.float32)
t = np.clip(n1 * 1.3 - 0.2 + (1 - heel) * 0.3, 0, 1)[..., None]
rgb = dark * (1 - t) + light * t
col[..., :3] = np.clip(rgb, 0, 255).astype(np.uint8)
col[..., 3] = (alpha * 235).astype(np.uint8)
save("ayak_izi", col, normal_from_height(alpha * (0.6 + 0.4 * tread), 6.0))

# ------------------------------------------------------------- çamur sıçraması
W = H = 512
im = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(im)
for _ in range(90):
    r = abs(rng.normal(0, 1)) * 9 + 2
    cx, cy = rng.normal(256, 120, 2)
    d.ellipse((cx - r, cy - r * rng.uniform(0.6, 1.0), cx + r, cy + r * rng.uniform(0.6, 1.0)), fill=int(rng.uniform(140, 255)))
for _ in range(6):
    cx, cy = rng.normal(256, 60, 2)
    r = rng.uniform(25, 55)
    d.ellipse((cx - r, cy - r * 0.7, cx + r, cy + r * 0.7), fill=230)
im = im.filter(ImageFilter.GaussianBlur(1.6))
a = np.asarray(im, np.float32) / 255.0 * (0.55 + 0.45 * noise(W, H, 30))
col = np.zeros((H, W, 4), np.uint8)
col[..., 0], col[..., 1], col[..., 2] = 62, 43, 25
col[..., 3] = (np.clip(a, 0, 1) * 220).astype(np.uint8)
save("camur_lekesi", col, normal_from_height(a, 5.0))

# ------------------------------------------------------------- su birikintisi
W = H = 512
blob = np.zeros((H, W), np.float32)
yy, xx = np.mgrid[0:H, 0:W]
for _ in range(9):
    cx, cy = rng.normal(256, 70, 2)
    sx, sy = rng.uniform(50, 120), rng.uniform(40, 100)
    blob += np.exp(-(((xx - cx) / sx) ** 2 + ((yy - cy) / sy) ** 2))
blob += (noise(W, H, 60) - 0.5) * 0.7
m = np.clip((blob - 0.55) * 5.0, 0, 1)
edge = np.clip((blob - 0.55) * 2.0, 0, 1)
col = np.zeros((H, W, 4), np.uint8)
col[..., 0], col[..., 1], col[..., 2] = 34, 30, 26                  # ıslak zemin koyulaşır
col[..., 3] = (m * 120 + (1 - m) * edge * 70).astype(np.uint8)     # kenarda ince ıslak hale
ripple = noise(W, H, 18, 3) * 0.5 + np.sin(np.sqrt((xx - 256) ** 2 + (yy - 256) ** 2) * 0.25) * 0.08
save("su_birikintisi", col, normal_from_height(ripple * m, 3.0))

# ------------------------------------------------------------- mama kırıntısı / tozu
W = H = 512
im = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(im)
for _ in range(1400):
    r = abs(rng.normal(0, 1.2)) + 0.6
    ang = rng.uniform(0, 2 * math.pi)
    dist = abs(rng.normal(0, 1)) * 120
    cx, cy = 256 + math.cos(ang) * dist, 256 + math.sin(ang) * dist * 0.75
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=int(rng.uniform(120, 255)))
im = im.filter(ImageFilter.GaussianBlur(0.7))
dust = np.exp(-(((xx - 256) / 150) ** 2 + ((yy - 256) / 110) ** 2)) * 0.35 * noise(W, H, 25)
a = np.clip(np.asarray(im, np.float32) / 255.0 + dust, 0, 1)
col = np.zeros((H, W, 4), np.uint8)
t = noise(W, H, 8, 2)[..., None]
rgb = np.array([118, 74, 36]) * (1 - t) + np.array([160, 110, 60]) * t
col[..., :3] = rgb.astype(np.uint8)
col[..., 3] = (a * 230).astype(np.uint8)
save("mama_kirintisi", col)

# ------------------------------------------------------------- mama tanesi yüzeyi
W = H = 256
n = noise(W, H, 16, 4)
spk = (rng.random((H, W)) > 0.985).astype(np.float32)
rgb = np.stack([118 + n * 60 - spk * 50, 72 + n * 40 - spk * 35, 34 + n * 22 - spk * 15], -1)
Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").save(os.path.join(OUT, "kibble.png"))
print("OK", sorted(os.listdir(OUT)))

# ------------------------------------------------------------- sağ ayak (aynalı sol ayak; normalde X ters)
from PIL import ImageOps
for k in ["color", "normal"]:
    im = Image.open(os.path.join(OUT, "ayak_izi_%s.png" % k))
    m = ImageOps.mirror(im)
    if k == "normal":
        a = np.asarray(m).copy()
        a[..., 0] = 255 - a[..., 0]
        m = Image.fromarray(a)
    m.save(os.path.join(OUT, "ayak_izi_sag_%s.png" % k))

# ------------------------------------------------------------- harabe dükkân: örümcek ağı, toz, duvar lekesi
W = H = 512
im = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(im)
cx, cy = 0, 0          # köşe ağı: sol üst köşeden yayılır
spokes = [math.radians(a) for a in np.linspace(2, 88, 11)]
for a in spokes:
    d.line((cx, cy, cx + math.cos(a) * 700, cy + math.sin(a) * 700), fill=200, width=2)
for k in range(1, 22):
    r = k * 22 + rng.uniform(-4, 4)
    pts = []
    for a in spokes:
        rr = r * (1 + rng.uniform(-0.06, 0.06))
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    for i in range(len(pts) - 1):
        mx = (pts[i][0] + pts[i + 1][0]) / 2
        my = (pts[i][1] + pts[i + 1][1]) / 2
        sag = 6
        d.line([pts[i], (mx - sag * 0.3, my - sag * 0.3), pts[i + 1]], fill=170, width=1)
for _ in range(40):     # kopuk teller, toz
    x, y = rng.uniform(0, 380, 2)
    d.line((x, y, x + rng.uniform(-30, 30), y + rng.uniform(10, 60)), fill=120, width=1)
im = im.filter(ImageFilter.GaussianBlur(0.6))
a = np.asarray(im, np.float32) / 255.0
a *= np.clip(1.2 - np.sqrt(xx.astype(np.float32) ** 2 + yy.astype(np.float32) ** 2) / 520.0, 0, 1)
col = np.zeros((H, W, 4), np.uint8)
col[..., 0], col[..., 1], col[..., 2] = 235, 235, 228
col[..., 3] = (np.clip(a, 0, 1) * 255).astype(np.uint8)
save("orumcek_agi", col)

# toz: gri, lekeli, ayak izi kalıntılı
W = H = 512
yy, xx = np.mgrid[0:H, 0:W]
blob = np.exp(-(((xx - 256) / 210) ** 2 + ((yy - 256) / 190) ** 2))
dust = np.clip(blob * (0.55 + 0.6 * noise(W, H, 50)) - 0.08, 0, 1)
specks = (rng.random((H, W)) > 0.993).astype(np.float32)
a = np.clip(dust * 0.85 + specks * 0.6, 0, 1)
col = np.zeros((H, W, 4), np.uint8)
t = noise(W, H, 20, 3)
col[..., 0] = (88 + t * 34).astype(np.uint8); col[..., 1] = (82 + t * 30).astype(np.uint8); col[..., 2] = (72 + t * 26).astype(np.uint8)
col[..., 3] = (np.clip(a * 1.35, 0, 1) * 235).astype(np.uint8)
save("toz", col, normal_from_height(dust * 0.5, 2.0))

# duvar lekesi: rutubet / su izi (aşağı doğru akıntı)
W, H = 512, 768
yy, xx = np.mgrid[0:H, 0:W]
blob = np.zeros((H, W), np.float32)
for _ in range(6):
    cx, cy = rng.normal(256, 70), rng.normal(220, 60)
    blob += np.exp(-(((xx - cx) / rng.uniform(60, 130)) ** 2 + ((yy - cy) / rng.uniform(50, 110)) ** 2))
for _ in range(7):     # akıntı izleri
    x0 = rng.normal(256, 90)
    w = rng.uniform(6, 16)
    blob += np.exp(-((xx - x0 - np.sin(yy * 0.02) * 5) / w) ** 2) * np.clip((yy - 200) / 500.0, 0, 1) * np.clip(1.0 - (yy - 250) / 520.0, 0, 1) * 0.7
blob *= 0.6 + 0.6 * noise(W, H, 40)
a = np.clip(blob - 0.25, 0, 1)
ring = np.clip(1 - np.abs(blob - 0.45) * 8, 0, 1) * 0.5   # kurumuş kenar halkası
col = np.zeros((H, W, 4), np.uint8)
col[..., 0] = (92 - ring * 30).astype(np.uint8); col[..., 1] = (84 - ring * 30).astype(np.uint8); col[..., 2] = (62 - ring * 25).astype(np.uint8)
col[..., 3] = (np.clip(a * 0.8 + ring * 0.6, 0, 1) * 210).astype(np.uint8)
save("duvar_lekesi", col)
