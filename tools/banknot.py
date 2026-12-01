# Oyun parası banknotları (Aegean Pet Shop "OYUN PARASI"): her değer kendi canlı renginde.
# Doku düzeni eski modellerle aynı (1024x1024: üst yarı ön yüz, alt yarı arka yüz), böylece
# modellerin UV'si değişmeden kullanılır. Ön yüzde hayvan "gravürü" (PatiGram portresinden
# tek renkli baskı), giyoş desen, hologram şerit, filigran alanı, seri no.
# Çalıştırma: python3 tools/banknot.py <çıktı_klasörü>
import sys, os, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageFilter
OUT = sys.argv[1]
ROOT = os.path.join(os.path.dirname(__file__), "..")
os.makedirs(OUT, exist_ok=True)
SERIF = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
SANS = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
NOTES = {
    5: ((110, 62, 112), "kopek_chihuahua", "CHIHUAHUA"),
    10: ((176, 38, 42), "hamster", "HAMSTER"),
    20: ((34, 120, 74), "cennet_papagani", "PAPAĞAN"),
    50: ((214, 112, 24), "kedi_sfenks", "SFENKS KEDİ"),
    100: ((32, 88, 168), "labrador", "LABRADOR"),
    200: ((150, 40, 118), "kopek_corgi", "CORGİ"),
}


def font(p, s):
    try:
        return ImageFont.truetype(p, s)
    except OSError:
        return ImageFont.load_default()


def guilloche(d, cx, cy, r, col, n=36, w=2):
    for k in range(n):
        pts = []
        for t in np.linspace(0, 2 * math.pi, 240):
            rr = r * (0.78 + 0.22 * math.sin(7 * t + k * 0.35))
            pts.append((cx + rr * math.cos(t + k * 0.09), cy + rr * math.sin(t + k * 0.09)))
        d.line(pts + [pts[0]], fill=col, width=w)


def engraving(portrait, col, size):
    im = Image.open(portrait).convert("L").resize(size)
    im = ImageOps.autocontrast(im, cutoff=2)
    a = np.asarray(im, np.float32) / 255.0
    # Çizgi gravür: yatay çizgilerin kalınlığı koyuluğa göre
    h, w = a.shape
    yy = np.arange(h)[:, None]
    lines = (np.sin(yy * 1.3) * 0.5 + 0.5)
    ink = ((1.0 - a) > lines * 0.85).astype(np.float32)
    # Stüdyo zemini gravüre girmesin: oval maske, kenarlara doğru söner
    xx = np.arange(w)[None, :]
    r = np.sqrt(((xx - w / 2) / (w * 0.42)) ** 2 + ((yy - h * 0.55) / (h * 0.42)) ** 2)
    ink *= np.clip((1.0 - r) * 3.0, 0, 1)
    out = np.zeros((h, w, 4), np.uint8)
    out[..., 0], out[..., 1], out[..., 2] = col
    out[..., 3] = (ink * 235).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def side(val, col, portrait, animal, front, rng):
    W, H = 1024, 512
    dark = tuple(int(c * 0.55) for c in col)
    light = tuple(int(c + (255 - c) * 0.55) for c in col)
    im = Image.new("RGB", (W, H), light)
    d = ImageDraw.Draw(im)
    # zemin: renk geçişi + ince dalga çizgileri
    for y in range(H):
        t = y / H
        c = tuple(int(light[i] * (1 - t * 0.35) + col[i] * t * 0.35) for i in range(3))
        d.line((0, y, W, y), fill=c)
    for k in range(70):
        y0 = k * 8
        pts = [(x, y0 + 4 * math.sin(x * 0.03 + k)) for x in range(0, W + 8, 8)]
        d.line(pts, fill=tuple(int(c * 0.85) for c in light), width=1)
    guilloche(d, 700 if front else 300, 250, 170, tuple(int(c * 0.35 + light[i] * 0.65) for i, c in enumerate(col)), 22, 1)
    d.rectangle((10, 10, W - 10, H - 10), outline=dark, width=8)
    d.rectangle((26, 26, W - 26, H - 26), outline=col, width=3)
    big = font(SANS, 150); mid = font(SERIF, 42); small = font(SANS, 26); tiny = font(SANS, 20)
    if front:
        # filigran alanı + hologram şerit
        d.rounded_rectangle((60, 90, 230, 420), radius=20, fill=tuple(int(c * 0.6 + 255 * 0.4) for c in light))
        wm = engraving(portrait, tuple(int(c * 0.9) for c in light), (150, 150))
        im.paste(wm, (70, 175), wm)
        for x in range(255, 275, 4):
            hue = (x * 37) % 255
            d.line((x, 30, x, H - 30), fill=(200 + hue % 55, 180 + (hue * 3) % 75, 210 + (hue * 7) % 45), width=3)
        eng = engraving(portrait, dark, (300, 300))
        im.paste(eng, (560, 100), eng)
        d.text((300, 70), "AEGEAN PET SHOP", font=mid, fill=dark)
        d.text((305, 125), "OYUN PARASI · GAME MONEY", font=tiny, fill=col)
        d.text((300, 200), str(val), font=big, fill=dark)
        d.text((305, 380), "%d TÜRK LİRASI" % val, font=mid, fill=dark)
        d.text((305, 440), "%s%03d %06d" % ("ABCDEF"[rng.randint(0, 5)], val, rng.randint(0, 999999)), font=small, fill=(150, 20, 20))
        d.text((W - 170, 40), str(val), font=font(SANS, 70), fill=dark)
        d.text((60, H - 95), str(val), font=font(SANS, 60), fill=col)
    else:
        eng = engraving(portrait, col, (260, 260))
        im.paste(eng, (620, 120), eng)
        d.text((60, 40), str(val), font=font(SANS, 70), fill=dark)
        d.text((560, 50), "TÜRK LİRASI", font=mid, fill=dark)
        d.text((200, 190), str(val), font=font(SANS, 120), fill=dark)
        w = d.textlength(animal, font=mid)
        d.text((750 - w / 2, 400), animal, font=mid, fill=dark)
        d.text((W - 190, H - 100), str(val), font=font(SANS, 60), fill=col)
    return im.filter(ImageFilter.UnsharpMask(1, 60, 2))


rng = random.Random(3)
for val, (col, por, animal) in NOTES.items():
    path = os.path.join(ROOT, "assets", "ui", "sosyal", por + ".jpg")
    atlas = Image.new("RGB", (1024, 1024))
    atlas.paste(side(val, col, path, animal, True, rng), (0, 0))
    atlas.paste(side(val, col, path, animal, False, rng), (0, 512))
    atlas.save(os.path.join(OUT, "banknot_%d.jpg" % val), quality=92)
print("OK", sorted(os.listdir(OUT)))
