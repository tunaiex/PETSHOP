# Temizlik ve pislik modelleri (Blender, prosedürel):
#  - mama_taneleri.glb   : 3 çeşit kuru mama tanesi (kemik, halka, balık), ~1,3 cm, dokulu
#  - kaygan_zemin.glb    : sarı "DİKKAT KAYGAN ZEMİN" A tabelası (iki yüzü baskılı)
#  - temizlik_arabasi.glb: tekerlekli temizlik arabası: sıkmalı paspas kovası, paspas, süpürge,
#                          çöp torbası, sprey şişe
# Hepsi taban z=0, ön -Y (glTF +Z). Çalıştırma: python3 -I tools/blender/temizlik.py <proje kökü>
import bpy, bmesh, sys, math, os
from mathutils import Vector
ROOT = sys.argv[-1]
PROPS = os.path.join(ROOT, "assets", "models", "props")
TEX = os.path.join(ROOT, "assets", "textures", "kir")
from PIL import Image, ImageDraw, ImageFont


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


def obj(name, me, m):
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    me.materials.append(m)
    return o


def smooth(o, sub=1):
    for p in o.data.polygons:
        p.use_smooth = True
    if sub:
        md = o.modifiers.new("s", 'SUBSURF'); md.levels = sub; md.render_levels = sub


def cyl(name, r, h, loc, m, seg=24, r2=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = obj(name, me, m); smooth(o, 0); return o


def box(name, s, loc, m, bev=0.0):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.scale(bm, vec=Vector(s), verts=bm.verts)
    if bev:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bev, segments=2, affect='EDGES', profile=0.5)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    return obj(name, me, m)


def export(path):
    for o in bpy.context.scene.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
    print("OK", path)


def uv_box(o, k=1.0):
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.cube_project(cube_size=k)
    bpy.ops.object.mode_set(mode='OBJECT')
    o.select_set(False)


# ------------------------------------------------------------- mama taneleri
reset()
km = mat("Mama", (1, 1, 1), 0.75, img=os.path.join(TEX, "kibble.png"))
S = 0.013
# kemik: iki uçta topak, ortada çubuk
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
bmesh.ops.scale(bm, vec=Vector((S * 0.9, S * 0.32, S * 0.3)), verts=bm.verts)
for sx in (-1, 1):
    for sy in (-1, 1):
        g = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=S * 0.24)
        bmesh.ops.translate(bm, vec=Vector((sx * S * 0.45, sy * S * 0.16, 0)), verts=g["verts"])
me = bpy.data.meshes.new("Kemik"); bm.to_mesh(me); bm.free()
o = obj("Kemik", me, km); smooth(o, 1); uv_box(o, S * 2)
# halka (simit)
bpy.ops.mesh.primitive_torus_add(major_radius=S * 0.38, minor_radius=S * 0.17, major_segments=20, minor_segments=10, location=(0.03, 0, 0))
o = bpy.context.active_object; o.name = "Halka"; o.data.materials.append(km); o.scale.z = 0.75; smooth(o, 0); uv_box(o, S * 2)
# balık: yassı damla + kuyruk
bm = bmesh.new()
g = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=S * 0.4)
bmesh.ops.scale(bm, vec=Vector((1.3, 0.75, 0.45)), verts=g["verts"])
t = bmesh.ops.create_cone(bm, cap_ends=True, segments=3, radius1=S * 0.28, radius2=0.0, depth=S * 0.35)
bmesh.ops.rotate(bm, verts=t["verts"], cent=Vector(), matrix=__import__("mathutils").Matrix.Rotation(math.radians(-90), 3, 'Y'))
bmesh.ops.translate(bm, vec=Vector((S * 0.62, 0, 0)), verts=t["verts"])
bmesh.ops.translate(bm, vec=Vector((0.06, 0, 0)), verts=bm.verts)
me = bpy.data.meshes.new("Balik"); bm.to_mesh(me); bm.free()
o = obj("Balik", me, km); smooth(o, 1); uv_box(o, S * 2)
for o in list(bpy.context.scene.objects):
    bpy.context.view_layer.objects.active = o
    for md in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=md.name)
export(os.path.join(PROPS, "mama_taneleri.glb"))

# ------------------------------------------------------------- kaygan zemin tabelası
reset()
TW, TH = 512, 1024
im = Image.new("RGB", (TW, TH), (250, 205, 20))
d = ImageDraw.Draw(im)
F = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
f1 = ImageFont.truetype(F, 96); f2 = ImageFont.truetype(F, 64)
d.rectangle((14, 14, TW - 14, TH - 14), outline=(20, 20, 20), width=14)
for txt, y, f in [("DİKKAT", 90, f1), ("KAYGAN", 700, f2), ("ZEMİN", 790, f2)]:
    w = d.textlength(txt, font=f); d.text(((TW - w) / 2, y), txt, font=f, fill=(15, 15, 15))
# üçgen uyarı + kayan adam
d.polygon([(256, 240), (420, 560), (92, 560)], outline=(15, 15, 15), width=18)
d.ellipse((268, 330, 312, 374), fill=(15, 15, 15))                       # baş
d.line((285, 380, 240, 460), fill=(15, 15, 15), width=22)               # gövde
d.line((240, 460, 300, 520), fill=(15, 15, 15), width=18)               # bacak
d.line((240, 460, 180, 500), fill=(15, 15, 15), width=18)
d.line((270, 410, 330, 420), fill=(15, 15, 15), width=14)               # kol
d.line((130, 535, 380, 535), fill=(15, 15, 15), width=10)               # zemin
for i in range(4):
    d.arc((150 + i * 50, 520, 190 + i * 50, 550), 180, 360, fill=(15, 15, 15), width=6)
tex = os.path.join(TEX, "kaygan_zemin.png"); im.save(tex)
yel = mat("Tabela", (1, 1, 1), 0.45, img=tex)
plastic = mat("SariPlastik", (0.98, 0.75, 0.05), 0.4)
Wd, Hd, A = 0.3, 0.62, math.radians(14)
for side in (-1, 1):
    bm = bmesh.new()
    v = [bm.verts.new(p) for p in [(-Wd / 2, 0, 0), (Wd / 2, 0, 0), (Wd / 2, 0, Hd), (-Wd / 2, 0, Hd)]]
    f = bm.faces.new(v if side < 0 else v[::-1])
    uv = bm.loops.layers.uv.new("UVMap")
    for lp in f.loops:
        co = lp.vert.co
        lp[uv].uv = ((co.x + Wd / 2) / Wd if side < 0 else 1 - (co.x + Wd / 2) / Wd, co.z / Hd)
    me = bpy.data.meshes.new("Yuz"); bm.to_mesh(me); bm.free()
    o = obj("Yuz", me, yel)
    sl = o.modifiers.new("k", 'SOLIDIFY'); sl.thickness = 0.008
    # A tabela: alt kenarlar açık, üst kenarlar tepede birleşir
    o.rotation_euler.x = side * A
    o.location.y = side * math.sin(A) * Hd
box("Tutamak", (0.12, 0.03, 0.03), (0, 0, Hd * math.cos(A) + 0.02), plastic, 0.008)
bpy.ops.object.select_all(action='SELECT')
for o in bpy.context.scene.objects:
    bpy.context.view_layer.objects.active = o
    for md in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=md.name)
export(os.path.join(PROPS, "kaygan_zemin.glb"))

# ------------------------------------------------------------- temizlik arabası
reset()
yellow = mat("SariKova", (0.96, 0.72, 0.05), 0.35)
grey = mat("GriPlastik", (0.28, 0.3, 0.32), 0.5)
black = mat("SiyahLastik", (0.03, 0.03, 0.03), 0.8)
steel = mat("Celik", (0.75, 0.76, 0.78), 0.3, 1.0)
mop = mat("PaspasPamuk", (0.88, 0.86, 0.8), 0.95)
wood = mat("Sap", (0.15, 0.32, 0.6), 0.4)
water = mat("KirliSu", (0.25, 0.28, 0.22), 0.05)
blue = mat("Sprey", (0.15, 0.5, 0.85), 0.25)
bag = mat("CopTorbasi", (0.05, 0.05, 0.06), 0.35)
# şasi
box("Sasi", (0.9, 0.48, 0.05), (0, 0, 0.1), grey, 0.012)
for x in (-0.38, 0.38):
    for y in (-0.19, 0.19):
        c = cyl("Teker", 0.05, 0.035, (0, 0, 0), black, 20)
        c.rotation_euler.x = math.radians(90)
        c.location = (x, y + (0.02 if y > 0 else -0.02), 0.05)
# kova: konik silindir, içinde kirli su, üstünde sıkma aparatı
cyl("Kova", 0.17, 0.3, (-0.18, 0, 0.27), yellow, 32, 0.19)
cyl("Su", 0.165, 0.01, (-0.18, 0, 0.36), water, 32)
box("Sikma", (0.2, 0.28, 0.16), (-0.18, 0.02, 0.5), grey, 0.02)
box("SikmaKolu", (0.03, 0.03, 0.42), (-0.06, 0.1, 0.68), steel, 0.008)
# paspas: sap + pamuk saçak (kovada)
cyl("PaspasSapi", 0.013, 1.25, (-0.2, -0.05, 0.95), wood, 12)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.11, location=(-0.2, -0.05, 0.36), segments=16, ring_count=10)
pm = bpy.context.active_object; pm.name = "PaspasSacak"; pm.scale = (1, 1, 0.8); pm.data.materials.append(mop)
# süpürge: sap + fırça
s = cyl("SupurgeSapi", 0.012, 1.2, (0.3, 0.16, 0.75), wood, 12); s.rotation_euler.x = math.radians(-8)
box("SupurgeFirca", (0.3, 0.07, 0.1), (0.3, 0.06, 0.18), black, 0.01)
# çöp torbası askısı ve torba
for ax in (0.13, 0.41):
    cyl("AskiCubuk", 0.008, 0.62, (ax, -0.2, 0.43), steel, 10)
box("AskiUst", (0.3, 0.02, 0.02), (0.27, -0.2, 0.74), steel, 0.004)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.16, location=(0.27, -0.05, 0.4), segments=18, ring_count=12)
b = bpy.context.active_object; b.name = "Torba"; b.scale = (1, 0.8, 1.35); b.data.materials.append(bag)
# sprey şişe
cyl("Sprey", 0.035, 0.18, (0.05, -0.15, 0.22), blue, 16)
box("SpreyBas", (0.03, 0.05, 0.04), (0.05, -0.17, 0.33), grey, 0.006)
export(os.path.join(PROPS, "temizlik_arabasi.glb"))
