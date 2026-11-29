# AegeanEats ürün ailesi: etiketli ambalajlar (doypack poşet, kavanoz, şişe, karton kutu).
# Etiketler PIL ile çizilir (marka logosu, ürün adı, tat şeridi, hayvan fotoğrafı),
# Blender'da ambalaja UV ile giydirilir, tek mesh + tek malzeme GLB olarak çıkar.
# Ayrıca telefon mağazası için ürün ikonu (prod_<id>.png) üretir.
# Çalıştırma: python3 -I tools/blender/aegeaneats_urunler.py <proje_kökü>
import bpy, bmesh, math, sys, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter
ROOT = sys.argv[-1]
MODELS = os.path.join(ROOT, "assets/models/products")
ICONS = os.path.join(ROOT, "assets/ui/icons")
PHOTOS = os.path.join(ROOT, "assets/ui/sosyal")
FB = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
FR = "/usr/share/fonts/opentype/inter/Inter-SemiBold.otf"
if not os.path.exists(FR):
    FR = FB

# id, şekil, ölçü (g, y, d metre), ana renk, vurgu renk, başlık, alt başlık, foto
PRODUCTS = [
    ("ae_kemirgen", "bag", (0.16, 0.24, 0.07), (0.93, 0.78, 0.25), (0.45, 0.28, 0.1), "KEMİRGEN YEMİ", "Hamster & Tavşan · 500 g", "hamster"),
    ("ae_kedi_odul", "box", (0.12, 0.17, 0.05), (0.62, 0.18, 0.45), (0.98, 0.82, 0.4), "KEDİ ÖDÜL ÇUBUĞU", "Somonlu · 10'lu paket", "kedi_munchkin"),
    ("ae_kopek_odul", "jar", (0.11, 0.15, 0.11), (0.85, 0.42, 0.12), (0.2, 0.15, 0.1), "KÖPEK BİSKÜVİSİ", "Kuzulu ödül · 300 g", "labrador"),
    ("ae_kus_kraker", "box", (0.07, 0.24, 0.04), (0.2, 0.55, 0.3), (0.98, 0.85, 0.3), "KUŞ KRAKERİ", "Ballı · 2'li", "cennet_papagani"),
    ("ae_su_duzenleyici", "bottle", (0.065, 0.19, 0.065), (0.12, 0.42, 0.78), (0.85, 0.95, 1.0), "AQUA SAFE", "Su düzenleyici · 250 ml", ""),
    ("ae_ilac", "bottle", (0.05, 0.13, 0.05), (0.85, 0.15, 0.18), (1.0, 1.0, 1.0), "AQUA MED", "Beyaz benek · 100 ml", ""),
    ("ae_artemia", "box", (0.13, 0.09, 0.025), (0.85, 0.3, 0.35), (0.95, 0.95, 0.9), "DONUK ARTEMİA", "Balık için · 100 g", ""),
    ("ae_kum", "bag", (0.22, 0.30, 0.08), (0.86, 0.78, 0.6), (0.3, 0.25, 0.18), "AKVARYUM KUMU", "Doğal · 5 kg", ""),
    ("ae_filtre", "box", (0.16, 0.22, 0.09), (0.15, 0.18, 0.22), (0.3, 0.75, 0.95), "AQUA FLOW 400", "İç filtre · 400 L/s", ""),
    ("ae_dekor", "box", (0.2, 0.14, 0.1), (0.5, 0.45, 0.38), (0.95, 0.9, 0.8), "DEKOR TAŞ SETİ", "Doğal taş · 6 parça", ""),
    ("ae_kafes_yemi_civciv", "bag", (0.15, 0.22, 0.06), (0.96, 0.85, 0.35), (0.6, 0.35, 0.1), "CİVCİV YEMİ", "Başlangıç · 1 kg", ""),
]


# ---------------------------------------------------------------- etiket
def logo(d, x, y, s, light):
    c = (255, 255, 255) if light else (20, 40, 60)
    # dalga simgesi
    for k in range(3):
        d.arc((x, y + k * 9 * s, x + 46 * s, y + 30 * s + k * 9 * s), 200, 340, fill=c, width=int(5 * s))
    f = ImageFont.truetype(FB, int(34 * s))
    d.text((x + 54 * s, y), "AegeanEats", font=f, fill=c)


def label(p, W=1024, H=1024):
    pid, shape, size, main, acc, title, sub, photo = p
    M = tuple(int(v * 255) for v in main); A = tuple(int(v * 255) for v in acc)
    im = Image.new("RGB", (W, H), M)
    d = ImageDraw.Draw(im)
    # Ön yüz: sol yarı (u 0..0.5). Arka: sağ yarı.
    fw = W // 2
    for side in (0, 1):
        x0 = side * fw
        # yumuşak degrade
        for yy in range(H):
            k = yy / H
            col = tuple(int(M[i] * (1.08 - 0.25 * k)) for i in range(3))
            d.line((x0, yy, x0 + fw, yy), fill=tuple(min(255, c) for c in col))
        light = sum(M) < 420
        logo(d, x0 + 40, 50, 1.6, light)
        if side == 0:
            # Fotoğraf penceresi
            if photo and os.path.exists(os.path.join(PHOTOS, photo + ".jpg")):
                ph = Image.open(os.path.join(PHOTOS, photo + ".jpg")).convert("RGB")
                ph = ph.crop((60, 60, 420, 420)).resize((360, 360))
                mask = Image.new("L", (360, 360), 0)
                ImageDraw.Draw(mask).ellipse((0, 0, 360, 360), fill=255)
                im.paste(ph, (x0 + (fw - 360) // 2, 260), mask)
                d.ellipse((x0 + (fw - 360) // 2 - 6, 254, x0 + (fw + 360) // 2 + 6, 626), outline=A, width=10)
            else:
                # su damlası / kabarcık süsü
                for k in range(6):
                    r = 30 + k * 14
                    cx = x0 + fw // 2 + int(math.sin(k * 1.7) * 90)
                    cy = 300 + k * 50
                    d.ellipse((cx - r // 3, cy - r // 3, cx + r // 3, cy + r // 3), outline=A, width=6)
            # tat şeridi
            d.rectangle((x0, 660, x0 + fw, 760), fill=A)
            f1 = ImageFont.truetype(FB, 46 if len(title) < 15 else 38)
            tw = d.textlength(title, font=f1)
            d.text((x0 + (fw - tw) / 2, 683), title, font=f1, fill=M if sum(A) > 400 else (255, 255, 255))
            f2 = ImageFont.truetype(FR, 30)
            tw = d.textlength(sub, font=f2)
            d.text((x0 + (fw - tw) / 2, 800), sub, font=f2, fill=(255, 255, 255) if light else (30, 30, 30))
        else:
            f2 = ImageFont.truetype(FR, 26)
            lines = ["İçindekiler: doğal içerik,", "vitamin ve mineraller.", "", "Türkiye'de üretilmiştir.", "Serin ve kuru yerde saklayınız.",
                     "", "www.aegeaneats.com.tr"]
            for i, ln in enumerate(lines):
                d.text((x0 + 50, 300 + i * 44), ln, font=f2, fill=(255, 255, 255) if light else (30, 30, 30))
            # barkod
            bx, by = x0 + 140, 760
            d.rectangle((bx - 14, by - 14, bx + 254, by + 134), fill=(255, 255, 255))
            import random
            random.seed(hash(pid) & 0xffff)
            xx = bx
            while xx < bx + 240:
                w = random.choice([2, 3, 5])
                d.rectangle((xx, by, xx + w, by + 100), fill=(0, 0, 0))
                xx += w + random.choice([2, 3, 4])
    im = im.filter(ImageFilter.SMOOTH)
    path = os.path.join(MODELS, pid + "_etiket.png")
    im.save(path)
    return path, im


# ---------------------------------------------------------------- ambalaj
def mat_for(tex, rough, metal=0.0):
    m = bpy.data.materials.new("AE"); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(tex)
    m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    return m


def uv_box(bm, uvl, g, h, dd, bulge):
    """Kutu/poşet: ön yüz (-Y) u 0..0.5, arka (+Y) u 0.5..1; yan/üst/alt kenar rengi (u ~0.25, v 0.02)."""
    for f in bm.faces:
        n = f.normal
        for lp in f.loops:
            co = lp.vert.co
            if n.y < -0.5:
                lp[uvl].uv = (0.5 * (co.x / g + 0.5), co.z / h)
            elif n.y > 0.5:
                lp[uvl].uv = (0.5 + 0.5 * (0.5 - co.x / g), co.z / h)
            else:
                lp[uvl].uv = (0.25, 0.97 if co.z > h * 0.5 else 0.03)


def make_box(g, h, dd, bulge=0.0, seal=False):
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
    bm.free()
    bm = bmesh.new()
    nx, nz = 8, 10
    # ön ve arka yüzleri ızgara, yanlar şerit: kapalı bir "yastık" (poşet) ya da düz kutu
    verts = {}
    def V(i, j, side):
        key = (i, j, side)
        if key not in verts:
            x = (i / nx - 0.5) * g
            z = j / nz * h
            yb = dd * 0.5
            if bulge > 0:
                bx = math.sin(math.pi * i / nx); bz = math.sin(math.pi * j / nz)
                yb = dd * 0.5 * (0.35 + 0.65 * bx * bz) if 0 < j < nz else dd * 0.08
            verts[key] = bm.verts.new((x, -yb if side == 0 else yb, z))
        return verts[key]
    for side in (0, 1):
        for i in range(nx):
            for j in range(nz):
                q = (V(i, j, side), V(i + 1, j, side), V(i + 1, j + 1, side), V(i, j + 1, side))
                bm.faces.new(q if side == 1 else q[::-1])
    # kenarlar
    for i in range(nx):
        for j in (0, nz):
            q = (V(i, j, 0), V(i + 1, j, 0), V(i + 1, j, 1), V(i, j, 1))
            bm.faces.new(q if j == nz else q[::-1])
    for j in range(nz):
        for i in (0, nx):
            q = (V(i, j, 0), V(i, j + 1, 0), V(i, j + 1, 1), V(i, j, 1))
            bm.faces.new(q if i == 0 else q[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if seal:
        # poşet üst kaynak bandı
        for v in bm.verts:
            if v.co.z > h * 0.93:
                v.co.y *= 0.15
    return bm


def make_cyl(r, h, neck=False):
    bm = bmesh.new()
    seg = 28
    if neck:
        prof = [(0.0, 0.0), (r, 0.0), (r, h * 0.08), (r, h * 0.75), (r, h * 0.78), (r * 0.45, h * 0.88), (r * 0.42, h), (0.0, h)]
    else:
        prof = [(0.0, 0.0), (r, 0.0), (r, h * 0.08), (r, h * 0.88), (r, h * 0.92), (r * 1.02, h * 0.93), (r * 1.02, h), (0.0, h)]
    rings = []
    for (pr, pz) in prof:
        ring = [bm.verts.new((pr * math.cos(a), pr * math.sin(a), pz)) for a in [k / seg * math.tau for k in range(seg)]]
        rings.append(ring)
    for a in range(len(rings) - 1):
        for k in range(seg):
            k2 = (k + 1) % seg
            try:
                bm.faces.new((rings[a][k], rings[a][k2], rings[a + 1][k2], rings[a + 1][k]))
            except ValueError:
                pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def uv_cyl(bm, uvl, h, label_lo, label_hi):
    for f in bm.faces:
        for lp in f.loops:
            co = lp.vert.co
            a = (math.atan2(co.y, co.x) / math.tau + 0.5) % 1.0      # -Y (ön) = u 0.25
            z = co.z / h
            fz = sum(v.co.z for v in f.verts) / len(f.verts) / h
            if label_lo - 1e-3 <= fz <= label_hi + 1e-3 and abs(f.normal.z) < 0.6:
                lp[uvl].uv = (a, min(max((z - label_lo) / (label_hi - label_lo), 0.0), 1.0) * 0.9 + 0.05)
            else:
                lp[uvl].uv = (0.25, 0.97)


def build(p):
    pid, shape, size, main, acc, title, sub, photo = p
    bpy.ops.wm.read_factory_settings(use_empty=True)
    tex, img = label(p)
    g, h, dd = size
    if shape in ("bag", "box"):
        bm = make_box(g, h, dd, bulge=1.0 if shape == "bag" else 0.0, seal=shape == "bag")
        uvl = bm.loops.layers.uv.new("UV")
        uv_box(bm, uvl, g, h, dd, shape == "bag")
        rough = 0.45 if shape == "bag" else 0.7
    else:
        r = g * 0.5
        bm = make_cyl(r, h, neck=shape == "bottle")
        uvl = bm.loops.layers.uv.new("UV")
        uv_cyl(bm, uvl, h, 0.08, 0.75 if shape == "bottle" else 0.88)
        rough = 0.3
    me = bpy.data.meshes.new(pid); bm.to_mesh(me); bm.free()
    for poly in me.polygons:
        poly.use_smooth = shape != "box"
    me.materials.append(mat_for(tex, rough))
    o = bpy.data.objects.new(pid, me); bpy.context.scene.collection.objects.link(o)
    if shape == "jar" or shape == "bottle":
        # kapak
        cap = bpy.data.meshes.new(pid + "_kapak")
        cb = bmesh.new()
        rr = g * 0.5 * (1.05 if shape == "jar" else 0.48)
        hh = 0.03 if shape == "jar" else 0.035
        bmesh.ops.create_cone(cb, cap_ends=True, segments=24, radius1=rr, radius2=rr, depth=hh)
        bmesh.ops.translate(cb, vec=(0, 0, h + hh * 0.5 - (0.005 if shape == "jar" else 0.0)), verts=cb.verts)
        cuv = cb.loops.layers.uv.new("UV")
        for f in cb.faces:
            for lp in f.loops:
                lp[cuv].uv = (0.25, 0.03)
        cb.to_mesh(cap); cb.free()
        cap.materials.append(o.data.materials[0])
        co = bpy.data.objects.new(pid + "_kapak", cap); bpy.context.scene.collection.objects.link(co)
        bpy.ops.object.select_all(action='DESELECT')
        o.select_set(True); co.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.join()
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    out = os.path.join(MODELS, pid + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
    # İkon: ön etiketin kırpılmış hali, yuvarlak köşeli kart
    front = img.crop((0, 0, 512, 1024)).resize((128, 256))
    ic = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    ic.paste(front, (64, 0))
    ic.save(os.path.join(ICONS, "prod_" + pid + ".png"))
    print("OK", pid, len(me.polygons))


os.makedirs(MODELS, exist_ok=True)
for p in PRODUCTS:
    build(p)
