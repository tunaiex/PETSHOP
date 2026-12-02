# AegeanEats ürünleri v2: gerçek ambalaj gibi.
#  - Doypack: ön/arka yastık panel, körüklü taban (ayakta durur), tırtıklı üst kaynak bandı,
#    yırtma çentiği ve askı deliği izi
#  - Kutu: yuvarlatılmış kenarlar, ön/arka/yan yüzlerde ayrı baskı
#  - Şişe: omuzlu lathe profili, boyun dişi, tırtıklı çocuk kilitli kapak
#  - Kavanoz: geniş ağız, tırtıklı vidalı kapak
# Etiketler (PIL): degrade + desen, marka şeridi, kahraman görseli (Blender'da render edilmiş
# gerçek mama taneleri + fotoğraftan kesilmiş hayvan ya da balık), büyük ürün adı, rozetler,
# gramaj rozeti; arkada besin tablosu, kullanım tablosu, barkod, geri dönüşüm.
# Pürüzlülük haritası: zemin mat lak, görseller parlak.
# Ayrıca telefon mağazası ikonu: ürünün kendisinin şeffaf zeminli render'ı.
# Çalıştırma: python3 -I tools/blender/aegeaneats_urunler.py <proje_kökü>
#   yalnız bazıları: python3 -I tools/blender/aegeaneats_urunler.py -- ae_kum ae_ilac <proje_kökü>
import bpy, bmesh, math, sys, os, random
import numpy as np
from mathutils import Vector, Matrix
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
ROOT = sys.argv[-1]
MODELS = os.path.join(ROOT, "assets/models/products")
ICONS = os.path.join(ROOT, "assets/ui/icons")
PHOTOS = os.path.join(ROOT, "assets/ui/sosyal")
PROPS = os.path.join(ROOT, "assets/models/props")
WORK = os.path.join(ROOT, "tools/blender/_cache/ambalaj")      # ara çıktılar (git dışı)
os.makedirs(WORK, exist_ok=True)
FB = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
FR = "/usr/share/fonts/opentype/inter/Inter-SemiBold.otf" if os.path.exists("/usr/share/fonts/opentype/inter/Inter-SemiBold.otf") else FB

# id, şekil, ölçü (g, y, d), ana renk, vurgu, başlık, alt başlık, görsel ("kibble:hayvan" | "fish:x" | "rock" | ...), rozetler, gramaj
PRODUCTS = [
    ("ae_kemirgen", "pouch", (0.16, 0.24, 0.08), (0.95, 0.74, 0.18), (0.42, 0.24, 0.08), "KEMİRGEN YEMİ", "Hamster & Tavşan", "kibble:hamster", ["Tahılsız", "C Vitaminli"], "500 g"),
    ("ae_kafes_yemi_civciv", "pouch", (0.15, 0.22, 0.075), (0.98, 0.86, 0.32), (0.55, 0.32, 0.08), "CİVCİV YEMİ", "Başlangıç yemi", "seed:", ["Kolay sindirim", "Yerli üretim"], "1 kg"),
    ("ae_kum", "pouch", (0.22, 0.30, 0.1), (0.84, 0.76, 0.58), (0.26, 0.22, 0.16), "AKVARYUM KUMU", "Doğal dere kumu", "sand:", ["pH nötr", "Yıkanmış"], "5 kg"),
    ("ae_kedi_odul", "box", (0.12, 0.17, 0.05), (0.58, 0.16, 0.42), (0.98, 0.82, 0.4), "KEDİ ÖDÜL ÇUBUĞU", "Somonlu", "kibble:kedi_munchkin", ["%60 Somon", "Şekersiz"], "10'lu"),
    ("ae_kus_kraker", "box", (0.08, 0.24, 0.045), (0.16, 0.5, 0.28), (0.98, 0.85, 0.3), "KUŞ KRAKERİ", "Ballı & tohumlu", "seed:cennet_papagani", ["Bal", "Darı"], "2'li"),
    ("ae_artemia", "box", (0.13, 0.09, 0.03), (0.82, 0.24, 0.3), (0.95, 0.95, 0.9), "DONUK ARTEMİA", "Tropikal balıklar için", "fish:neon", ["Protein", "Dondurulmuş"], "100 g"),
    ("ae_filtre", "box", (0.16, 0.22, 0.09), (0.1, 0.14, 0.2), (0.25, 0.72, 0.95), "AQUA FLOW 400", "İç filtre · 400 L/saat", "fish:palyaco", ["Sessiz", "3 kademe"], "5 W"),
    ("ae_dekor", "box", (0.2, 0.14, 0.1), (0.42, 0.38, 0.32), (0.95, 0.88, 0.7), "DEKOR TAŞ SETİ", "Doğal Ege taşı", "rock:", ["6 parça", "Akvaryuma uygun"], "1,5 kg"),
    ("ae_su_duzenleyici", "bottle", (0.065, 0.19, 0.065), (0.1, 0.38, 0.75), (0.85, 0.95, 1.0), "AQUA SAFE", "Su düzenleyici", "fish:lepistes", ["Klor giderir"], "250 ml"),
    ("ae_ilac", "bottle", (0.05, 0.13, 0.05), (0.82, 0.12, 0.16), (1.0, 1.0, 1.0), "AQUA MED", "Beyaz benek tedavisi", "fish:japon", ["Hızlı etki"], "100 ml"),
    ("ae_kopek_odul", "jar", (0.11, 0.15, 0.11), (0.85, 0.42, 0.12), (0.22, 0.14, 0.08), "KÖPEK BİSKÜVİSİ", "Kuzulu ödül", "kibble:labrador", ["Kuzulu", "Diş sağlığı"], "300 g"),
]


# ---------------------------------------------------------------- yardımcı görseller
def render_kibble_hero(path):
    """Gerçek mama taneleri yığını (Blender, şeffaf zemin)"""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    src = os.path.join(PROPS, "mama_taneleri.glb")
    bpy.ops.import_scene.gltf(filepath=src)
    kib = [o for o in sc.objects if o.type == 'MESH']
    # gerçek mama rengi: tane başına farklı kahve tonu, fırınlanmış pürüzlü yüzey
    km = bpy.data.materials.new("Tane"); km.use_nodes = True
    nt = km.node_tree; bs = nt.nodes["Principled BSDF"]
    oi = nt.nodes.new("ShaderNodeObjectInfo"); cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.elements[0].color = (0.06, 0.025, 0.009, 1); cr.color_ramp.elements[1].color = (0.24, 0.1, 0.035, 1)
    nt.links.new(oi.outputs["Random"], cr.inputs[0]); nt.links.new(cr.outputs[0], bs.inputs["Base Color"])
    bs.inputs["Roughness"].default_value = 0.55
    nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 900.0; nz.inputs["Detail"].default_value = 8.0
    bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.5; bp.inputs["Distance"].default_value = 0.0004
    nt.links.new(nz.outputs["Fac"], bp.inputs["Height"]); nt.links.new(bp.outputs["Normal"], bs.inputs["Normal"])
    for o in kib:
        o.data.materials.clear(); o.data.materials.append(km)
    rnd = random.Random(3)
    for i in range(650):
        o = rnd.choice(kib).copy(); sc.collection.objects.link(o)
        r = abs(rnd.gauss(0, 0.032)); a = rnd.uniform(0, 6.283)
        o.location = (math.cos(a) * r * 1.6, math.sin(a) * r, 0.06 * math.exp(-(r * r) / 0.0012) * rnd.uniform(0.6, 1.0))
        o.rotation_euler = (rnd.uniform(0, 6.3), rnd.uniform(0, 6.3), rnd.uniform(0, 6.3))
        o.scale = (0.9, 0.9, 0.9)
    for o in kib:
        o.hide_render = True
    cam = bpy.data.cameras.new("c"); cam.lens = 85
    co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
    co.location = (0, -0.3, 0.16); co.rotation_euler = (math.radians(64), 0, 0)
    for loc, e in [((-0.3, -0.4, 0.6), 20), ((0.4, -0.2, 0.3), 6)]:
        L = bpy.data.lights.new("a", "AREA"); L.energy = e; L.size = 0.4
        lo = bpy.data.objects.new("a", L); sc.collection.objects.link(lo); lo.location = loc
        lo.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.2
    sc.render.film_transparent = True
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.use_denoising = True
    sc.view_settings.view_transform = 'AgX'
    sc.render.resolution_x = 640; sc.render.resolution_y = 400
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def cutout(photo):
    """Stüdyo portresinden hayvanı kes: satır başına zemin rengi tahmini + kenardan taşma dolgusu
    (hayvanın beyaz tüyleri kenara bağlı olmadığı için silinmez)"""
    im = Image.open(os.path.join(PHOTOS, photo + ".jpg")).convert("RGB")
    im = im.resize((512, int(512 * im.height / im.width)), Image.LANCZOS)
    a = np.asarray(im, np.float32)
    h, w, _ = a.shape
    edge = np.concatenate([a[:, :12], a[:, -12:]], 1).mean(1)          # (h, 3) satır zemini
    diff = np.sqrt(((a - edge[:, None, :]) ** 2).sum(-1))
    bgish = diff < 13.0
    # yer gölgesi: zeminle aynı ton, biraz daha koyu (yalnız alt yarıda)
    lum = a.mean(-1) + 1e-3; elum = edge.mean(-1) + 1e-3
    chrom = a / lum[..., None]; echrom = edge / elum[..., None]
    cd = np.abs(chrom - echrom[:, None, :]).sum(-1)
    ratio = lum / elum[:, None]
    shadow = (cd < 0.045) & (ratio > 0.55) & (ratio < 0.9) & (diff < 55)
    shadow[: int(h * 0.5)] = False
    bgish |= shadow
    reach = np.zeros_like(bgish)
    reach[0, :] = reach[-1, :] = True; reach[:, 0] = reach[:, -1] = True
    reach &= bgish
    for _ in range(2000):
        g = reach.copy()
        g[1:] |= reach[:-1]; g[:-1] |= reach[1:]; g[:, 1:] |= reach[:, :-1]; g[:, :-1] |= reach[:, 1:]
        g &= bgish
        if (g == reach).all():
            break
        reach = g
    # yumuşak gölge zemini de at (hayvanın altındaki koyu leke): alt %15'te zemine yakın tonlar
    m = (~reach).astype(np.uint8) * 255
    mask = Image.fromarray(m).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.0))
    out = im.convert("RGBA"); out.putalpha(mask)
    bb = mask.point(lambda v: 255 if v > 100 else 0).getbbox()
    return out.crop(bb) if bb else out


def fit(img, box_w, box_h):
    k = min(box_w / img.width, box_h / img.height)
    return img.resize((max(1, int(img.width * k)), max(1, int(img.height * k))), Image.LANCZOS)


def badge(d, cx, cy, r, text, fill, ink):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=fill, outline=(255, 255, 255), width=5)
    f = ImageFont.truetype(FB, int(r * 0.36))
    words = text.split(" ")
    lines = [" ".join(words[:len(words) // 2 + len(words) % 2]), " ".join(words[len(words) // 2 + len(words) % 2:])] if len(text) > 8 and len(words) > 1 else [text]
    for i, ln in enumerate(lines):
        tw = d.textlength(ln, font=f)
        d.text((cx - tw / 2, cy - r * 0.22 * len(lines) + i * r * 0.44), ln, font=f, fill=ink)


def logo(d, x, y, s, col):
    for k in range(3):
        d.arc((x, y + k * 9 * s, x + 46 * s, y + 30 * s + k * 9 * s), 200, 340, fill=col, width=int(5 * s))
    d.text((x + 54 * s, y - 2 * s), "AegeanEats", font=ImageFont.truetype(FB, int(36 * s)), fill=col)


KIBBLE_HERO = os.path.join(WORK, "hero_mama.png")


def hero_image(kind):
    t, arg = kind.split(":")
    if t == "kibble" or t == "seed":
        base = Image.open(KIBBLE_HERO).convert("RGBA")
        if t == "seed":
            # tohum: taneleri sarıya kaydır
            r, g, b, a = base.split()
            base = Image.merge("RGBA", (r.point(lambda v: min(255, int(v * 1.25 + 20))), g.point(lambda v: min(255, int(v * 1.15 + 10))), b, a))
        if arg:
            ani = cutout(arg)
            canvas = Image.new("RGBA", (640, 620), (0, 0, 0, 0))
            ani = fit(ani, 430, 430)
            canvas.paste(ani, ((640 - ani.width) // 2 + 60, 20), ani)
            canvas.alpha_composite(fit(base, 560, 350), (0, 260))
            return canvas
        return base
    if t == "fish":
        f = Image.open(os.path.join(ROOT, "assets/ui/icons/fish_%s.png" % arg)).convert("RGBA")
        canvas = Image.new("RGBA", (640, 520), (0, 0, 0, 0))
        d = ImageDraw.Draw(canvas)
        rnd = random.Random(len(arg))
        for _ in range(18):        # kabarcıklar
            x, y, r = rnd.randint(40, 600), rnd.randint(20, 500), rnd.randint(6, 22)
            d.ellipse((x - r, y - r, x + r, y + r), outline=(255, 255, 255, 170), width=3)
        big = fit(f, 520, 380)
        canvas.alpha_composite(big, ((640 - big.width) // 2, 70))
        return canvas
    if t == "sand" or t == "rock":
        canvas = Image.new("RGBA", (640, 420), (0, 0, 0, 0))
        d = ImageDraw.Draw(canvas)
        rnd = random.Random(5)
        if t == "sand":
            for _ in range(5000):
                x = rnd.gauss(320, 140); y = 250 + abs(rnd.gauss(0, 60)) * (1 - abs(x - 320) / 400)
                c = rnd.randint(150, 230)
                d.point((x, y), fill=(c, int(c * 0.9), int(c * 0.72), 255))
            canvas = canvas.filter(ImageFilter.GaussianBlur(0.6))
        else:
            for i in range(7):
                cx, cy, rw, rh = rnd.randint(80, 560), rnd.randint(200, 330), rnd.randint(50, 110), rnd.randint(35, 70)
                g = rnd.randint(100, 170)
                d.ellipse((cx - rw, cy - rh, cx + rw, cy + rh), fill=(g, int(g * 0.95), int(g * 0.88), 255))
                d.ellipse((cx - rw * 0.6, cy - rh * 0.85, cx + rw * 0.3, cy - rh * 0.2), fill=(min(255, g + 45), min(255, g + 42), min(255, g + 38), 255))
            canvas = canvas.filter(ImageFilter.GaussianBlur(1.2))
        return canvas
    return Image.new("RGBA", (10, 10), (0, 0, 0, 0))


# ---------------------------------------------------------------- etiket (ön: sol yarı, arka: sağ yarı, 2048x1024)
def label(p):
    pid, shape, size, main, acc, title, sub, hero, badges, weight = p
    W, H = 2048, 1024
    M = tuple(int(v * 255) for v in main); A = tuple(int(v * 255) for v in acc)
    dark = sum(M) < 420
    ink = (255, 255, 255) if dark else (28, 24, 20)
    im = Image.new("RGBA", (W, H), M + (255,))
    d = ImageDraw.Draw(im)
    rough = Image.new("L", (W, H), 150)          # mat lak zemin
    rd = ImageDraw.Draw(rough)
    for side in (0, 1):
        x0 = side * 1024
        for yy in range(H):
            k = yy / H
            c = tuple(min(255, int(M[i] * (1.12 - 0.32 * k))) for i in range(3))
            d.line((x0, yy, x0 + 1024, yy), fill=c + (255,))
        # ince desen: çapraz pati izleri
        rnd = random.Random(side * 7 + len(pid))
        for _ in range(26):
            x, y, s = x0 + rnd.randint(0, 1000), rnd.randint(0, 1000), rnd.randint(14, 24)
            c = tuple(min(255, int(v * 1.08 + 6)) for v in M) + (255,)
            d.ellipse((x - s, y - s * 0.8, x + s, y + s * 0.8), fill=c)
            for kk in range(4):
                aa = math.radians(-150 + kk * 40)
                d.ellipse((x + math.cos(aa) * s * 1.4 - s * 0.35, y + math.sin(aa) * s * 1.2 - s * 0.35,
                           x + math.cos(aa) * s * 1.4 + s * 0.35, y + math.sin(aa) * s * 1.2 + s * 0.35), fill=c)
        # marka şeridi
        d.rounded_rectangle((x0 + 210, 60, x0 + 814, 160), radius=50, fill=(255, 255, 255, 255))
        logo(d, x0 + 262, 82, 1.45, (18, 70, 96))
    # --- ön yüz
    x0 = 0
    if hero:
        hi = hero_image(hero)
        hi = fit(hi, 760, 470)
        # parlak görsel alanı
        glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        gd.ellipse((x0 + 160, 230, x0 + 864, 690), fill=tuple(min(255, v + 60) for v in M) + (140,))
        im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(40)))
        im.alpha_composite(hi, (x0 + (1024 - hi.width) // 2, 210))
        rd.rectangle((x0 + 150, 210, x0 + 874, 690), fill=60)
    d = ImageDraw.Draw(im)
    # ürün adı (gölgeli)
    f1 = ImageFont.truetype(FB, 96 if len(title) <= 12 else (80 if len(title) <= 15 else 68))
    tw = d.textlength(title, font=f1)
    for dx, dy in [(4, 5)]:
        d.text((x0 + (1024 - tw) / 2 + dx, 700 + dy), title, font=f1, fill=(0, 0, 0, 110))
    d.text((x0 + (1024 - tw) / 2, 700), title, font=f1, fill=ink)
    # tat / çeşit kurdelesi
    d.rounded_rectangle((x0 + 170, 818, x0 + 854, 890), radius=36, fill=A + (255,))
    f2 = ImageFont.truetype(FB, 46)
    tw = d.textlength(sub, font=f2)
    d.text((x0 + (1024 - tw) / 2, 826), sub, font=f2, fill=M if sum(A) > 420 else (255, 255, 255))
    # rozetler ve gramaj
    for i, b in enumerate(badges[:2]):
        badge(d, x0 + 120 + i * 0, 300 + i * 190, 78, b, A + (255,), M if sum(A) > 420 else (255, 255, 255))
    d.rounded_rectangle((x0 + 760, 905, x0 + 990, 990), radius=20, fill=(255, 255, 255, 255))
    f3 = ImageFont.truetype(FB, 50)
    tw = d.textlength(weight, font=f3)
    d.text((x0 + 875 - tw / 2, 915), weight, font=f3, fill=(28, 24, 20))
    d.text((x0 + 60, 925), "TÜRKİYE'DE ÜRETİLDİ", font=ImageFont.truetype(FB, 30), fill=ink)
    # --- arka yüz
    x0 = 1024
    fh = ImageFont.truetype(FB, 40); fr = ImageFont.truetype(FR, 28)
    d.text((x0 + 80, 200), title, font=fh, fill=ink)
    d.rounded_rectangle((x0 + 70, 270, x0 + 954, 640), radius=18, fill=(255, 255, 255, 235))
    d.text((x0 + 100, 290), "ANALİTİK BİLEŞENLER", font=ImageFont.truetype(FB, 30), fill=(28, 24, 20))
    rows = [("Ham protein", "%28"), ("Ham yağ", "%14"), ("Ham kül", "%7"), ("Ham selüloz", "%3"), ("Nem", "%9")]
    for i, (k, v) in enumerate(rows):
        y = 345 + i * 56
        d.line((x0 + 100, y + 44, x0 + 924, y + 44), fill=(200, 200, 200), width=2)
        d.text((x0 + 100, y), k, font=fr, fill=(40, 40, 40))
        d.text((x0 + 840, y), v, font=fr, fill=(40, 40, 40))
    lines = ["Serin ve kuru yerde saklayınız.", "Ağzı açıldıktan sonra 6 hafta içinde tüketiniz.", "www.aegeaneats.com.tr  ·  0 850 PATİ 00"]
    for i, ln in enumerate(lines):
        d.text((x0 + 80, 670 + i * 42), ln, font=fr, fill=ink)
    bx, by = x0 + 640, 820
    d.rectangle((bx - 14, by - 14, bx + 290, by + 140), fill=(255, 255, 255, 255))
    rnd = random.Random(len(pid) * 31)
    xx = bx
    while xx < bx + 276:
        w = rnd.choice([2, 3, 5]); d.rectangle((xx, by, xx + w, by + 104), fill=(0, 0, 0, 255)); xx += w + rnd.choice([2, 3, 4])
    d.text((bx + 10, by + 108), "8 690000 %06d" % (len(pid) * 4211 % 999999), font=ImageFont.truetype(FR, 22), fill=(0, 0, 0))
    # geri dönüşüm simgesi
    d.ellipse((x0 + 90, 830, x0 + 210, 950), outline=ink, width=8)
    d.text((x0 + 128, 862), "♻", font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 48), fill=ink)
    col = im.convert("RGB").filter(ImageFilter.UnsharpMask(1.2, 50, 2))
    path = os.path.join(WORK, pid + "_etiket.jpg"); col.save(path, quality=92)
    rpath = os.path.join(WORK, pid + "_rough.png"); rough.filter(ImageFilter.GaussianBlur(3)).save(rpath)
    return path, rpath, col


# ---------------------------------------------------------------- malzeme
def material(tex, rough_tex, base_rough, metal=0.0, crinkle=0.0):
    m = bpy.data.materials.new("AE"); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(tex)
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    r = nt.nodes.new("ShaderNodeTexImage"); r.image = bpy.data.images.load(rough_tex); r.image.colorspace_settings.name = 'Non-Color'
    mp = nt.nodes.new("ShaderNodeMath"); mp.operation = 'MULTIPLY'; mp.inputs[1].default_value = base_rough / 0.59
    nt.links.new(r.outputs["Color"], mp.inputs[0]); nt.links.new(mp.outputs[0], b.inputs["Roughness"])
    b.inputs["Metallic"].default_value = metal
    if "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = 0.35
        b.inputs["Coat Roughness"].default_value = 0.08
    return m


# ---------------------------------------------------------------- geometri
def pouch(g, h, dd):
    """Doypack: ön/arka panel yastık şeklinde, altta körük (oval taban), üstte düz kaynak bandı"""
    bm = bmesh.new()
    nx, nz = 16, 22
    rows = []
    seal = h * 0.88
    for j in range(nz + 1):
        z = j / nz * h
        ring = []
        for side in (0, 1):
            for i in range(nx + 1):
                u = i / nx
                x = (u - 0.5) * g
                if z <= seal:
                    zt = z / seal
                    # gövde kalınlığı: tabanda körük açık, üstte kapanır
                    th = dd * 0.5 * (math.sin(math.pi * u) ** 0.6) * (1.0 - zt ** 2.2 * 0.92) * (0.85 + 0.15 * math.sin(math.pi * min(1.0, zt * 1.6)))
                    if j == 0:
                        th *= 0.95
                else:
                    th = 0.0012
                y = -th if side == 0 else th
                ring.append(bm.verts.new((x if side == 0 else -x, y, z)))
        rows.append(ring)
    n = len(rows[0])
    for j in range(nz):
        for i in range(n):
            i2 = (i + 1) % n
            bm.faces.new((rows[j][i], rows[j][i2], rows[j + 1][i2], rows[j + 1][i]))
    # alt ve üst kapak
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[nz])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # tırtıklı kaynak: üst kenar zikzak
    for v in rows[nz]:
        k = round((v.co.x / g + 0.5) * 60)
        v.co.z -= 0.003 if k % 2 else 0.0
    return bm


def box(g, h, dd):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((g, dd, h)), verts=bm.verts)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(g, dd, h) * 0.06, segments=3, affect='EDGES', profile=0.5)
    bmesh.ops.translate(bm, vec=Vector((0, 0, h / 2)), verts=bm.verts)
    return bm


def lathe(prof, seg=40):
    bm = bmesh.new(); rings = []
    for (pr, pz) in prof:
        rings.append([bm.verts.new((pr * math.cos(a), pr * math.sin(a), pz)) for a in [k / seg * math.tau for k in range(seg)]])
    for a in range(len(rings) - 1):
        for k in range(seg):
            k2 = (k + 1) % seg
            try:
                bm.faces.new((rings[a][k], rings[a][k2], rings[a + 1][k2], rings[a + 1][k]))
            except ValueError:
                pass
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def cap(r, h, z0, ribs=48):
    prof = []
    bm = bmesh.new(); rings = []
    seg = ribs * 2
    for (pz) in [0.0, h * 0.1, h * 0.9, h]:
        ring = []
        for k in range(seg):
            a = k / seg * math.tau
            rr = r * (1.0 if (k % 2 == 0 or pz in (0.0, h)) else 0.965)
            if pz == h:
                rr *= 0.92
            ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), z0 + pz)))
        rings.append(ring)
    for a in range(len(rings) - 1):
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((rings[a][k], rings[a][k2], rings[a + 1][k2], rings[a + 1][k]))
    bm.faces.new(rings[-1]); bm.faces.new(rings[0][::-1])
    return bm


def uv_planar(bm, uvl, g, h, d):
    """Ön (-Y) sol yarı, arka (+Y) sağ yarı; yanlar ön görselin kenar rengi, alt/üst zemin"""
    for f in bm.faces:
        n = f.normal
        for lp in f.loops:
            co = lp.vert.co
            if abs(n.z) > 0.8:
                lp[uvl].uv = (0.06, 0.5)
            elif n.y < -0.25:
                lp[uvl].uv = (0.5 * (co.x / g + 0.5), co.z / h)
            elif n.y > 0.25:
                lp[uvl].uv = (0.5 + 0.5 * (0.5 - co.x / g), co.z / h)
            else:
                lp[uvl].uv = (0.02 if co.x < 0 else 0.48, co.z / h)


def uv_lathe(bm, uvl, h, lo, hi):
    for f in bm.faces:
        fz = sum(v.co.z for v in f.verts) / len(f.verts) / h
        for lp in f.loops:
            co = lp.vert.co
            a = (math.atan2(co.y, co.x) / math.tau + 0.5) % 1.0       # -Y (ön) = u 0.25
            if lo <= fz <= hi and abs(f.normal.z) < 0.6:
                lp[uvl].uv = (a, (co.z / h - lo) / (hi - lo))
            else:
                lp[uvl].uv = (0.06, 0.5)


def build(p):
    pid, shape, size, main, acc = p[:5]
    tex, rtex, img = label(p)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    g, h, dd = size
    parts = []
    if shape == "pouch":
        bm = pouch(g, h, dd); uvl = bm.loops.layers.uv.new("UV"); uv_planar(bm, uvl, g, h, dd)
        mat = material(tex, rtex, 0.32)
    elif shape == "box":
        bm = box(g, h, dd); uvl = bm.loops.layers.uv.new("UV"); uv_planar(bm, uvl, g, h, dd)
        mat = material(tex, rtex, 0.5)
    elif shape == "bottle":
        r = g * 0.5
        prof = [(0, 0), (r * 0.92, 0), (r, h * 0.03), (r, h * 0.66), (r * 0.98, h * 0.7), (r * 0.62, h * 0.8), (r * 0.36, h * 0.86), (r * 0.36, h * 0.92)]
        bm = lathe(prof); uvl = bm.loops.layers.uv.new("UV"); uv_lathe(bm, uvl, h, 0.05, 0.65)
        mat = material(tex, rtex, 0.22)
    else:  # jar
        r = g * 0.5
        prof = [(0, 0), (r * 0.94, 0), (r, h * 0.04), (r, h * 0.84), (r * 0.9, h * 0.88), (r * 0.88, h * 0.9)]
        bm = lathe(prof); uvl = bm.loops.layers.uv.new("UV"); uv_lathe(bm, uvl, h, 0.06, 0.82)
        mat = material(tex, rtex, 0.2)
    me = bpy.data.meshes.new(pid); bm.to_mesh(me); bm.free()
    for poly in me.polygons:
        poly.use_smooth = True
    me.materials.append(mat)
    o = bpy.data.objects.new(pid, me); bpy.context.scene.collection.objects.link(o)
    parts.append(o)
    if shape in ("bottle", "jar"):
        cm = bpy.data.materials.new("Kapak"); cm.use_nodes = True
        cb = cm.node_tree.nodes["Principled BSDF"]
        ccol = acc if shape == "bottle" else main
        cb.inputs["Base Color"].default_value = (ccol[0] * 0.85, ccol[1] * 0.85, ccol[2] * 0.85, 1)
        cb.inputs["Roughness"].default_value = 0.35
        rr = g * 0.5 * (0.42 if shape == "bottle" else 1.02)
        z0 = h * (0.9 if shape == "bottle" else 0.86)
        cbm = cap(rr, 0.04 if shape == "bottle" else 0.035, z0)
        cuv = cbm.loops.layers.uv.new("UV")
        cme = bpy.data.meshes.new(pid + "_kapak"); cbm.to_mesh(cme); cbm.free()
        for poly in cme.polygons:
            poly.use_smooth = False
        cme.materials.append(cm)
        co = bpy.data.objects.new(pid + "_kapak", cme); bpy.context.scene.collection.objects.link(co)
        parts.append(co)
    for o2 in parts:
        o2.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    out = os.path.join(MODELS, pid + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
    icon(pid)
    print("OK", pid)


def icon(pid):
    """Mağaza ikonu: ürünün şeffaf zeminli render'ı"""
    sc = bpy.context.scene
    obj = [o for o in sc.objects if o.type == 'MESH'][0]
    bb = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    lo = Vector([min(v[k] for v in bb) for k in range(3)]); hi = Vector([max(v[k] for v in bb) for k in range(3)])
    c = (lo + hi) / 2; r = (hi - lo).length
    cam = bpy.data.cameras.new("c"); cam.lens = 70
    co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
    dvec = Vector((0.45, -1.0, 0.25)).normalized()
    co.location = c + dvec * r * 2.3
    co.rotation_euler = (-dvec).to_track_quat('-Z', 'Y').to_euler()
    for loc, e in [((-1.2, -1.5, 1.4), 200), ((1.4, -0.4, 0.6), 70), ((0, 1.4, 1.2), 110)]:
        L = bpy.data.lights.new("a", "AREA"); L.energy = e * r * r; L.size = r
        lo2 = bpy.data.objects.new("a", L); sc.collection.objects.link(lo2); lo2.location = c + Vector(loc) * r
        lo2.rotation_euler = (c - lo2.location).to_track_quat('-Z', 'Y').to_euler()
    sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.3
    sc.render.film_transparent = True
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 32; sc.cycles.use_denoising = True
    sc.view_settings.view_transform = 'AgX'
    try:
        sc.view_settings.look = 'AgX - Punchy'
    except TypeError:
        pass
    sc.render.resolution_x = sc.render.resolution_y = 256
    sc.render.filepath = os.path.join(ICONS, "prod_" + pid + ".png")
    bpy.ops.render.render(write_still=True)


if not os.path.exists(KIBBLE_HERO):
    render_kibble_hero(KIBBLE_HERO)
only = sys.argv[sys.argv.index("--") + 1:-1] if "--" in sys.argv else []
for p in PRODUCTS:
    if not only or p[0] in only:
        build(p)
