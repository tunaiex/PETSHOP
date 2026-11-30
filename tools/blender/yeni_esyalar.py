# Yeni dükkân eşyaları (Blender, prosedürel):
#  - dokme_mama.glb : dökme mama standı: ceviz ayak + 4 şeffaf akrilik hazne, içlerinde farklı
#                     renkte mama (yığın + gerçek mama taneleri), kepçeler, fiyat kartları
#  - foto_kosesi.glb: PatiGram fotoğraf köşesi: baskılı fon duvarı, halka ışık, ahşap bank, halı
# Taban z=0, ön -Y (glTF +Z). Çalıştırma: python3 -I tools/blender/yeni_esyalar.py <proje kökü>
import bpy, bmesh, sys, math, os, random
from mathutils import Vector, Matrix
ROOT = sys.argv[-1]
PROPS = os.path.join(ROOT, "assets", "models", "props")
TEX = os.path.join(ROOT, "assets", "textures", "kir")
from PIL import Image, ImageDraw, ImageFont
F = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
random.seed(4)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, col, rough=0.5, metal=0.0, img=None, alpha=1.0, emit=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = 'BLENDED'
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*col, 1)
        b.inputs["Emission Strength"].default_value = emit
    if img:
        t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(img); t.image.pack()
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    return m


def link(name, me, m):
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    if m:
        me.materials.append(m)
    return o


def box(name, s, loc, m, bev=0.0):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.scale(bm, vec=Vector(s), verts=bm.verts)
    if bev:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bev, segments=2, affect='EDGES', profile=0.5)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    return link(name, me, m)


def cyl(name, r, h, loc, m, seg=24, rot=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=h)
    if rot:
        bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector(), matrix=rot)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = link(name, me, m)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def label_tex(path, lines, bg, fg, size=(256, 128)):
    im = Image.new("RGB", size, bg); d = ImageDraw.Draw(im)
    y = 10
    for txt, fs in lines:
        f = ImageFont.truetype(F, fs); w = d.textlength(txt, font=f)
        d.text(((size[0] - w) / 2, y), txt, font=f, fill=fg); y += fs + 8
    im.save(path)
    return path


def plane(name, w, h, loc, m, rot_x=90):
    bm = bmesh.new()
    v = [bm.verts.new(p) for p in [(-w / 2, 0, -h / 2), (w / 2, 0, -h / 2), (w / 2, 0, h / 2), (-w / 2, 0, h / 2)]]
    f = bm.faces.new(v[::-1])
    uv = bm.loops.layers.uv.new("UVMap")
    for lp in f.loops:
        lp[uv].uv = ((lp.vert.co.x + w / 2) / w, (lp.vert.co.z + h / 2) / h)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    return link(name, me, m)


def export(path):
    for o in bpy.context.scene.objects:
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
    print("OK", path)


# ------------------------------------------------------------- dökme mama standı
reset()
wood = mat("Ceviz", (0.2, 0.11, 0.05), 0.5)
acryl = mat("Akrilik", (0.85, 0.9, 0.95), 0.02, alpha=0.1)
steel = mat("Celik", (0.8, 0.8, 0.82), 0.25, 1.0)
kibble_img = os.path.join(TEX, "kibble.png")
tones = [(1.0, 1.0, 1.0), (0.75, 0.55, 0.45), (1.15, 0.95, 0.7), (0.6, 0.42, 0.32)]
names = [("TAVUKLU", "45 ₺ / 500 g"), ("KUZULU", "52 ₺ / 500 g"), ("SOMONLU", "58 ₺ / 500 g"), ("KEDİ", "48 ₺ / 500 g")]
W, D, H = 1.2, 0.5, 0.75
box("Govde", (W, D, H), (0, 0, H / 2), wood, 0.015)
box("Ust", (W + 0.04, D + 0.04, 0.03), (0, 0, H + 0.015), wood, 0.008)
# önde süpürgelik ve kepçe askısı
box("Supurgelik", (W, 0.02, 0.08), (0, -D / 2 - 0.005, 0.04), mat("Koyu", (0.12, 0.08, 0.05), 0.6))
kib_src = None
for i in range(4):
    x = -W / 2 + W / 8 + i * W / 4
    bw, bd, bh = 0.24, 0.32, 0.42
    z0 = H + 0.03
    # şeffaf hazne (içi boş kutu): 4 yan duvar + kapak menteşesi
    for (sx, sy, lx, ly) in [(bw, 0.006, 0, -bd / 2), (bw, 0.006, 0, bd / 2), (0.006, bd, -bw / 2, 0), (0.006, bd, bw / 2, 0)]:
        box("Hazne", (sx, sy, bh), (x + lx, ly, z0 + bh / 2), acryl)
    box("Kapak", (bw + 0.01, bd + 0.01, 0.01), (x, 0.0, z0 + bh + 0.005), acryl)
    box("Menteşe", (bw, 0.012, 0.012), (x, bd / 2, z0 + bh + 0.01), steel)
    # mama yığını (üstü tümsekli) + taneler
    km = mat("Mama%d" % i, tones[i], 0.8, img=kibble_img)
    fill = 0.55 + random.random() * 0.25
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=8, y_segments=10, size=0.5)
    bmesh.ops.scale(bm, vec=Vector((bw - 0.01, bd - 0.01, 1)), verts=bm.verts)
    for v in bm.verts:
        r = (v.co.x / (bw / 2)) ** 2 + (v.co.y / (bd / 2)) ** 2
        v.co.z = 0.04 * max(0.0, 1 - r) + random.uniform(-0.006, 0.006)
    top = bm.faces[:]
    ret = bmesh.ops.extrude_face_region(bm, geom=top)
    for v in [e for e in ret["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.z = -bh * fill
    bmesh.ops.translate(bm, vec=Vector((x, 0, z0 + bh * fill)), verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uvl = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for lp in f.loops:
            lp[uvl].uv = (lp.vert.co.x * 6, (lp.vert.co.y + lp.vert.co.z) * 6)
    me = bpy.data.meshes.new("Yigin"); bm.to_mesh(me); bm.free()
    link("Yigin", me, km)
    # fiyat kartı
    tp = label_tex(os.path.join(TEX, "dokme_etiket_%d.png" % i), [(names[i][0], 34), (names[i][1], 26)], (250, 246, 236), (40, 30, 20))
    plane("Etiket", 0.2, 0.1, (x, -D / 2 - 0.012, H - 0.12), mat("Etiket%d" % i, (1, 1, 1), 0.6, img=tp))
# kepçeler (kancada)
for i in range(2):
    x = -0.3 + i * 0.6
    cyl("KepceSap", 0.008, 0.16, (x, -D / 2 - 0.03, 0.5), steel, 10)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.045, location=(x, -D / 2 - 0.05, 0.4), segments=14, ring_count=8)
    k = bpy.context.active_object; k.name = "Kepce"; k.scale = (1, 0.7, 0.6); k.data.materials.append(steel)
# gerçek mama taneleri: üstte birkaç tane (mama_taneleri.glb)
src = os.path.join(PROPS, "mama_taneleri.glb")
if os.path.exists(src):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=src)
    kib = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
    for i in range(4):
        x = -W / 2 + W / 8 + i * W / 4
        z = H + 0.03 + 0.42 * 0.7
        for j in range(10):
            o = random.choice(kib).copy()
            bpy.context.scene.collection.objects.link(o)
            o.location = (x + random.uniform(-0.08, 0.08), random.uniform(-0.12, 0.12), z + 0.03 + random.uniform(-0.01, 0.02))
            o.rotation_euler = (random.uniform(-0.4, 0.4), random.uniform(-0.4, 0.4), random.uniform(0, 6.28))
            o.scale = (1.4, 1.4, 1.4)
    for o in kib:
        bpy.data.objects.remove(o)
export(os.path.join(PROPS, "dokme_mama.glb"))

# ------------------------------------------------------------- PatiGram fotoğraf köşesi
reset()
TW, TH = 1024, 1100
im = Image.new("RGB", (TW, TH))
d = ImageDraw.Draw(im)
for y in range(TH):
    t = y / TH
    d.line((0, y, TW, y), fill=(int(20 + 40 * t), int(150 - 60 * t), int(160 - 50 * t)))
# pati izleri deseni
for _ in range(70):
    cx, cy, s = random.randint(0, TW), random.randint(0, TH), random.randint(16, 34)
    c = (255, 255, 255)
    d.ellipse((cx - s, cy - s * 0.8, cx + s, cy + s * 0.8), fill=(int(c[0] * 0.25 + 30), int(c[1] * 0.25 + 120), int(c[2] * 0.25 + 130)))
    for k in range(4):
        a = math.radians(-150 + k * 40)
        d.ellipse((cx + math.cos(a) * s * 1.5 - s * 0.38, cy + math.sin(a) * s * 1.3 - s * 0.38, cx + math.cos(a) * s * 1.5 + s * 0.38, cy + math.sin(a) * s * 1.3 + s * 0.38),
                  fill=(60, 150, 160))
f1 = ImageFont.truetype(F, 96); f2 = ImageFont.truetype(F, 60)
for txt, y, f, col in [("#PatiGram", 120, f1, (255, 255, 255)), ("AEGEAN PET SHOP", 250, f2, (255, 214, 120))]:
    w = d.textlength(txt, font=f); d.text(((TW - w) / 2, y), txt, font=f, fill=col)
d.rounded_rectangle((180, 380, TW - 180, 900), radius=40, outline=(255, 255, 255), width=10)
f3 = ImageFont.truetype(F, 44)
txt = "Dostunla bir kare!"; w = d.textlength(txt, font=f3); d.text(((TW - w) / 2, 930), txt, font=f3, fill=(255, 255, 255))
bgp = os.path.join(TEX, "patigram_fon.png"); im.save(bgp)
fon = mat("Fon", (1, 1, 1), 0.7, img=bgp)
white = mat("Beyaz", (0.95, 0.95, 0.95), 0.4)
black = mat("Siyah", (0.05, 0.05, 0.06), 0.4, 0.5)
ring = mat("HalkaIsik", (1.0, 0.97, 0.9), 0.3, emit=6.0)
wood2 = mat("AcikAhsap", (0.62, 0.45, 0.28), 0.55)
rug = mat("Hali", (0.92, 0.85, 0.72), 0.95)
Wf, Hf = 2.0, 2.2
box("FonCerceve", (Wf + 0.08, 0.06, Hf + 0.08), (0, 0.32, Hf / 2 + 0.04), white, 0.01)
plane("FonBaski", Wf, Hf, (0, 0.285, Hf / 2 + 0.04), fon)
for sx in (-1, 1):
    box("Ayak", (0.06, 0.45, 0.04), (sx * (Wf / 2 - 0.1), 0.15, 0.02), white, 0.01)
# halka ışık: tripod + emissive torus
cyl("Tripod", 0.012, 1.5, (0.75, -0.55, 0.75), black, 10)
for a in range(3):
    ang = math.radians(a * 120)
    leg = cyl("TripodAyak", 0.009, 0.5, (0, 0, 0), black, 8)
    leg.rotation_euler = (math.radians(25) * math.cos(ang), math.radians(25) * math.sin(ang), 0)
    leg.location = (0.75 + math.sin(ang) * 0.1, -0.55 - math.cos(ang) * 0.1, 0.22)
bpy.ops.mesh.primitive_torus_add(major_radius=0.22, minor_radius=0.025, major_segments=40, minor_segments=10, location=(0.75, -0.55, 1.55), rotation=(math.radians(90), 0, math.radians(-25)))
t = bpy.context.active_object; t.name = "HalkaIsik"; t.data.materials.append(ring)
# ahşap bank + halı
box("BankOturak", (1.0, 0.38, 0.05), (0, -0.05, 0.42), wood2, 0.012)
for sx in (-1, 1):
    box("BankAyak", (0.05, 0.34, 0.4), (sx * 0.44, -0.05, 0.2), wood2, 0.008)
bpy.ops.mesh.primitive_cylinder_add(radius=0.9, depth=0.012, vertices=48, location=(0, -0.25, 0.006))
r = bpy.context.active_object; r.name = "Hali"; r.scale = (1.2, 0.8, 1); r.data.materials.append(rug)
export(os.path.join(PROPS, "foto_kosesi.glb"))
