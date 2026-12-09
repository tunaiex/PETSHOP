# Google Play / Android görselleri: uygulama simgesi (192, 512), uyarlanabilir simge katmanları (432)
# ve mağaza öne çıkan görseli (1024x500). 4 kat büyük çizilip küçültülür (yumuşak kenar).
# Çalıştırma: python3 tools/magaza_gorselleri.py <proje kökü> [arka plan ekran görüntüsü]
import sys, os, math
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = sys.argv[1]
SHOT = sys.argv[2] if len(sys.argv) > 2 else ""
OUT = os.path.join(ROOT, "assets", "store")
os.makedirs(OUT, exist_ok=True)
FONT = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
TEAL, DEEP = (32, 178, 170), (12, 52, 92)


def gradient(w, h, a, b):
    im = Image.new("RGB", (w, h))
    px = im.load()
    for y in range(h):
        for x in range(w):
            t = min(1.0, (x * 0.35 + y) / (h * 1.2))
            px[x, y] = tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))
    return im


def paw(d, cx, cy, s, col):
    # taban yastığı (yuvarlak üçgen) + 4 parmak
    d.ellipse((cx - 0.34 * s, cy - 0.05 * s, cx + 0.34 * s, cy + 0.42 * s), fill=col)
    d.ellipse((cx - 0.48 * s, cy + 0.08 * s, cx - 0.12 * s, cy + 0.40 * s), fill=col)
    d.ellipse((cx + 0.12 * s, cy + 0.08 * s, cx + 0.48 * s, cy + 0.40 * s), fill=col)
    for ang, r in ((-58, 0.50), (-20, 0.56), (20, 0.56), (58, 0.50)):
        a = math.radians(ang - 90)
        x, y = cx + math.cos(a) * r * s, cy + 0.05 * s + math.sin(a) * r * s
        d.ellipse((x - 0.13 * s, y - 0.16 * s, x + 0.13 * s, y + 0.16 * s), fill=col)


def fish(d, cx, cy, s, col, eye):
    d.ellipse((cx - 0.5 * s, cy - 0.28 * s, cx + 0.35 * s, cy + 0.28 * s), fill=col)
    d.polygon([(cx + 0.25 * s, cy), (cx + 0.62 * s, cy - 0.3 * s), (cx + 0.62 * s, cy + 0.3 * s)], fill=col)
    d.ellipse((cx - 0.32 * s, cy - 0.1 * s, cx - 0.18 * s, cy + 0.04 * s), fill=eye)


def icon_art(size, bg=True, scale=1.0):
    S = size * 4
    if bg:
        base = gradient(S, S, TEAL, DEEP)
        mask = Image.new("L", (S, S), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, S - 1, S - 1), radius=int(S * 0.22), fill=255)
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        im.paste(base, (0, 0), mask)
    else:
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    # yumuşak gölge
    sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    PX, PY, PS = 0.5 - 0.06 * scale, 0.5 + 0.06 * scale, 0.56 * scale
    paw(ImageDraw.Draw(sh), S * PX, S * PY, S * PS, (0, 20, 40, 110))
    sh = sh.filter(ImageFilter.GaussianBlur(S * 0.02))
    im.alpha_composite(sh, (int(S * 0.012), int(S * 0.02)))
    d = ImageDraw.Draw(im)
    paw(d, S * PX, S * (PY - 0.02 * scale), S * PS, (255, 255, 255, 255))
    FX, FY = 0.5 + 0.27 * scale, 0.5 - 0.31 * scale
    fish(d, S * FX, S * FY, S * 0.17 * scale, (255, 138, 40, 255), (20, 30, 50, 255))
    # kabarcıklar (balığın ağzından yukarı)
    for bx, by, br in ((FX - 0.12 * scale, FY - 0.06 * scale, 0.022 * scale), (FX - 0.15 * scale, FY - 0.12 * scale, 0.015 * scale), (FX - 0.11 * scale, FY - 0.17 * scale, 0.011 * scale)):
        d.ellipse((S * (bx - br), S * (by - br), S * (bx + br), S * (by + br)), outline=(255, 255, 255, 220), width=max(2, int(S * 0.006)))
    return im.resize((size, size), Image.LANCZOS)


icon_art(512).save(os.path.join(OUT, "ikon_512.png"))
icon_art(192).save(os.path.join(OUT, "ikon_192.png"))
# uyarlanabilir simge: ön plan güvenli alanda (orta %66), arka plan düz degrade
icon_art(432, bg=False, scale=0.66).save(os.path.join(OUT, "ikon_on_432.png"))
gradient(432, 432, TEAL, DEEP).save(os.path.join(OUT, "ikon_arka_432.png"))

# Öne çıkan görsel 1024x500: oyun görüntüsü + koyulaşan sol taraf + logo ve slogan
W, H = 1024, 500
if SHOT and os.path.isfile(SHOT):
    bg = Image.open(SHOT).convert("RGB")
    k = max(W / bg.width, H / bg.height)
    bg = bg.resize((int(bg.width * k), int(bg.height * k)), Image.LANCZOS)
    bg = bg.crop(((bg.width - W) // 2, (bg.height - H) // 2, (bg.width - W) // 2 + W, (bg.height - H) // 2 + H))
else:
    bg = gradient(W, H, TEAL, DEEP)
fg = Image.new("RGBA", (W, H), (0, 0, 0, 0))
px = fg.load()
for x in range(W):
    a = int(225 * max(0.0, 1.0 - x / (W * 0.62)) ** 1.2)
    for y in range(H):
        px[x, y] = (8, 30, 52, a)
bg = bg.convert("RGBA")
bg.alpha_composite(fg)
logo = icon_art(150)
bg.alpha_composite(logo, (48, 70))
d = ImageDraw.Draw(bg)
f1 = ImageFont.truetype(FONT, 64)
f2 = ImageFont.truetype(FONT, 30)
d.text((48, 240), "My Little", font=f1, fill=(255, 255, 255))
d.text((48, 308), "Petshop", font=f1, fill=(120, 230, 215))
d.text((50, 400), "Kendi pet shopunu kur ve büyüt", font=f2, fill=(235, 240, 245))
bg.convert("RGB").save(os.path.join(OUT, "one_cikan_1024x500.png"))
print("tamam", os.listdir(OUT))
