# Flat mop temizlik seti (gerçek ürüne benzer, 10 L):
#  - kova: açık gri mat dikdörtgen, yuvarlak köşeli, önde dikey kanallar; üstte pudra pembesi
#    çerçeve ve iki bölmeli iç hazne (yıkama + sıkma oluğu, silindir), pembe kemer kulp
#  - paspas: 40x12 cm düz başlık (gri plaka + koyu gri mikrofiber ped), pembe döner eklem,
#    teleskopik paslanmaz çelik sap, pembe kilit halkaları ve tutamak
# Çıktılar: temizlik_seti.glb (kova + kovaya yaslı paspas), paspas.glb (yalnız paspas, temizlik
# animasyonu için; orijin başlığın ortası, sap +Z yönünde)
# Çalıştırma: python3 -I tools/blender/flat_mop.py <proje kökü>
import bpy, bmesh, sys, math, os
from mathutils import Vector, Matrix
import numpy as np
from PIL import Image, ImageFilter
ROOT = sys.argv[-1]
PROPS = os.path.join(ROOT, "assets", "models", "props")
TEX = os.path.join(ROOT, "assets", "textures", "kir")

# mikrofiber dokusu
rng = np.random.default_rng(5)
n = rng.random((256, 256)).astype(np.float32)
im = Image.fromarray((n * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
a = np.asarray(im, np.float32) / 255.0
rgb = np.stack([60 + a * 40, 62 + a * 40, 66 + a * 42], -1)
fib = os.path.join(TEX, "mikrofiber.png")
Image.fromarray(rgb.astype(np.uint8)).save(fib)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, col, rough=0.5, metal=0.0, img=None):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if img:
        t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(img); t.image.pack()
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    return m


def link(name, me, m):
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = True
    return o


def rbox(name, s, loc, m, bev, seg=3):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.scale(bm, vec=Vector(s), verts=bm.verts)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bev, segments=seg, affect='EDGES', profile=0.5)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = link(name, me, m)
    o.data.shade_auto_smooth() if hasattr(o.data, "shade_auto_smooth") else None
    return o


def cyl(name, r, h, m, seg=24, r2=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    return link(name, me, m)


GREY = None


def build_mop(root_name):
    """Paspas: orijin başlığın alt ortası; sap +Z ekseninde (sonradan eğilir)."""
    bpy.ops.object.select_all(action='DESELECT')    # kova parçaları paspasa katılmasın
    parts = []
    head = rbox("MopPlaka", (0.40, 0.12, 0.016), (0, 0, 0.022), grey, 0.006)
    pad = rbox("MopPed", (0.41, 0.125, 0.014), (0, 0, 0.007), fiber, 0.006, 2)
    # plaka üstünde kaburgalar
    for i in range(5):
        parts.append(rbox("Kaburga", (0.006, 0.09, 0.006), (-0.12 + i * 0.06, 0, 0.032), grey, 0.002, 1))
    joint = rbox("Eklem", (0.04, 0.03, 0.03), (0, 0, 0.045), pink, 0.01)
    # sap: 3 boru, kalınlıklar azalıyor, aralarda pembe kilit halkası
    z = 0.06
    segs = [(0.0125, 0.42), (0.011, 0.42), (0.0098, 0.38)]
    for i, (r, h) in enumerate(segs):
        c = cyl("Sap%d" % i, r, h, steel, 20); c.location = (0, 0, z + h / 2)
        parts.append(c)
        z += h
        if i < len(segs) - 1:
            ring = cyl("Kilit%d" % i, r + 0.004, 0.035, pink, 20); ring.location = (0, 0, z - 0.01)
            parts.append(ring)
    grip = cyl("Tutamak", 0.0145, 0.12, pink, 20); grip.location = (0, 0, z + 0.05)
    cap = cyl("Uc", 0.012, 0.012, pink, 20, 0.006); cap.location = (0, 0, z + 0.116)
    for o in [head, pad, joint, grip, cap] + parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = head
    bpy.ops.object.join()
    mop = bpy.context.active_object
    mop.name = root_name
    bpy.ops.object.select_all(action='DESELECT')
    return mop


def build_bucket():
    L, Wd, H = 0.36, 0.16, 0.30
    body = rbox("Kova", (L, Wd, H), (0, 0, H / 2), grey, 0.03, 4)
    # içini boşalt: üstte pembe çerçeve kapatır, iç görünmez; ön yüzde dikey kanallar
    for i in range(6):
        rbox("Kanal", (0.006, 0.004, H * 0.62), (-0.05 + i * 0.02, -Wd / 2 - 0.001, H * 0.42), grey_dark, 0.002, 1)
    rbox("UstCerceve", (L + 0.012, Wd + 0.012, 0.03), (0, 0, H + 0.005), pink, 0.01)
    rbox("IcHazne", (L - 0.02, Wd - 0.02, 0.02), (0, 0, H + 0.012), pink_dark, 0.006)
    # iki oluk: yıkama (silindirli) ve sıkma
    rbox("YikamaOlugu", (0.15, 0.045, 0.02), (-0.08, 0.0, H + 0.016), grey_dark, 0.006)
    rol = cyl("Silindir", 0.012, 0.13, grey, 16); rol.rotation_euler.y = math.radians(90); rol.location = (-0.08, 0, H + 0.02)
    rbox("SikmaOlugu", (0.15, 0.03, 0.02), (0.085, 0.0, H + 0.016), grey_dark, 0.006)
    for x in (-0.15, 0.15):
        rbox("TutamakYuva", (0.03, Wd * 0.55, 0.05), (x, 0, H - 0.02), pink, 0.008)
    # kemer kulp (yarım halka)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.16, minor_radius=0.009, major_segments=40, minor_segments=10,
                                     location=(0, 0, H + 0.01), rotation=(math.radians(90), 0, 0))
    t = bpy.context.active_object; t.name = "Kulp"; t.data.materials.append(pink)
    bm = bmesh.new(); bm.from_mesh(t.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y < -0.002], context='VERTS')    # alt yarıyı sil (torus x-z düzleminde)
    bm.to_mesh(t.data); bm.free()
    for p in t.data.polygons:
        p.use_smooth = True
    t.scale = (1.0, 1.0, 0.85)


# ------------------------------------------------------------- set
reset()
grey = mat("GriPlastik", (0.52, 0.53, 0.54), 0.6)
grey_dark = mat("KoyuGri", (0.36, 0.37, 0.38), 0.65)
pink = mat("PudraPembe", (0.80, 0.52, 0.55), 0.45)
pink_dark = mat("KoyuPembe", (0.66, 0.42, 0.45), 0.5)
steel = mat("Paslanmaz", (0.82, 0.82, 0.84), 0.22, 1.0)
fiber = mat("Mikrofiber", (1, 1, 1), 0.95, img=fib)
build_bucket()
mop = build_mop("Paspas")
# kovaya yaslı paspas: başlık kovanın önünde yerde, sap kovanın yanına yaslı
mop.rotation_euler = (math.radians(-6), math.radians(-17), math.radians(12))
mop.location = (-0.32, -0.2, 0.0)
for o in bpy.context.scene.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(PROPS, "temizlik_seti.glb"), export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
print("OK set")

# ------------------------------------------------------------- yalnız paspas
reset()
grey = mat("GriPlastik", (0.52, 0.53, 0.54), 0.6)
pink = mat("PudraPembe", (0.80, 0.52, 0.55), 0.45)
steel = mat("Paslanmaz", (0.82, 0.82, 0.84), 0.22, 1.0)
fiber = mat("Mikrofiber", (1, 1, 1), 0.95, img=fib)
build_mop("Paspas")
for o in bpy.context.scene.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(PROPS, "paspas.glb"), export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
print("OK paspas")
