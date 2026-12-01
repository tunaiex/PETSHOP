# Harap dükkân parçaları (yeni oyunun başlangıcı; oyuncu temizleyip dükkânı adam eder):
#  - cop_yigini.glb   : buruşuk siyah çöp torbaları, buruşturulmuş gazeteler, ezik kutu, kırık tahta
#  - kirik_koliler.glb: yırtık, kapakları açık, devrilmiş karton koliler
#  - boya_seti.glb    : boya kovası (etiketli), rulo, boya teknesi, branda
#  - sigorta_kutusu.glb: duvara asılı sigorta kutusu (kapağı açık, şalterler); arka yüz y=0
# Çalıştırma: python3 -I tools/blender/harabe.py <proje kökü>
import bpy, bmesh, sys, math, os, random
from mathutils import Vector, Matrix
import numpy as np
from PIL import Image, ImageDraw, ImageFont
ROOT = sys.argv[-1]
PROPS = os.path.join(ROOT, "assets", "models", "props")
TEX = os.path.join(ROOT, "assets", "textures", "kir")
F = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
random.seed(11)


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


def finish(o, m, smooth=True):
    o.data.materials.clear(); o.data.materials.append(m)
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
    return o


def blob(name, size, loc, m, rough=0.25, sub=3, seed=0):
    """Buruşuk torba / kâğıt: ico küre + gürültü kaydırma"""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1.0, location=loc)
    o = bpy.context.active_object; o.name = name
    rnd = random.Random(seed)
    for v in o.data.vertices:
        n = v.co.normalized()
        f = 1 + rough * (math.sin(v.co.x * 7 + seed) * math.cos(v.co.y * 6) + rnd.uniform(-0.5, 0.5))
        v.co = n * f
    o.scale = size
    return finish(o, m)


def box(name, s, loc, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name; o.scale = s
    return finish(o, m, False)


def export(path):
    for o in bpy.context.scene.objects:
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
    print("OK", path)


def newsprint():
    p = os.path.join(TEX, "gazete.png")
    im = Image.new("RGB", (512, 512), (226, 222, 208)); d = ImageDraw.Draw(im)
    f = ImageFont.truetype(F, 40); d.text((20, 14), "EGE POSTASI", font=f, fill=(30, 30, 30))
    for y in range(80, 500, 12):
        for x0 in (20, 190, 350):
            d.line((x0, y, x0 + random.randint(100, 150), y), fill=(90, 90, 90), width=3)
    d.rectangle((190, 90, 330, 230), fill=(120, 120, 115))
    im.save(p)
    return p


def cardboard_tex():
    p = os.path.join(TEX, "karton.png")
    a = np.random.default_rng(2).random((256, 256))
    rgb = np.stack([150 + a * 25, 112 + a * 20, 70 + a * 14], -1)
    im = Image.fromarray(rgb.astype(np.uint8)); d = ImageDraw.Draw(im)
    for y in range(0, 256, 6):
        d.line((0, y, 256, y), fill=(140, 103, 64))
    d.rectangle((90, 100, 166, 156), outline=(60, 45, 30), width=3)
    im.save(p)
    return p


# ------------------------------------------------------------- çöp yığını
reset()
bag = mat("CopTorbasi", (0.035, 0.035, 0.04), 0.28)
paper = mat("Gazete", (1, 1, 1), 0.85, img=newsprint())
tin = mat("EzikKutu", (0.65, 0.12, 0.1), 0.35, 0.8)
plank = mat("EskiTahta", (0.35, 0.26, 0.17), 0.85)
blob("Torba1", (0.28, 0.24, 0.3), (0, 0, 0.27), bag, 0.18, 3, 1)
blob("Torba2", (0.22, 0.2, 0.24), (0.32, 0.12, 0.21), bag, 0.2, 3, 2)
blob("Torba3", (0.2, 0.18, 0.18), (-0.25, 0.2, 0.17), bag, 0.22, 3, 3)
for i in range(3):          # torba ağızları (düğüm)
    blob("Dugum", (0.04, 0.04, 0.06), [(0, 0, 0.58), (0.32, 0.12, 0.46), (-0.25, 0.2, 0.36)][i], bag, 0.3, 2, 10 + i)
for i in range(7):
    x, y = random.uniform(-0.55, 0.6), random.uniform(-0.45, 0.35)
    blob("Kagit", (0.06, 0.05, 0.045), (x, y, 0.04), paper, 0.45, 2, 20 + i)
bpy.ops.mesh.primitive_cylinder_add(radius=0.033, depth=0.08, location=(0.45, -0.3, 0.033), rotation=(math.radians(90), 0, 0.6))
c = bpy.context.active_object; c.name = "Kutu"; c.scale = (1, 1, 0.6); finish(c, tin)
box("Tahta", (0.8, 0.09, 0.02), (-0.1, -0.35, 0.03), plank, (0, math.radians(4), 0.3))
export(os.path.join(PROPS, "cop_yigini.glb"))

# ------------------------------------------------------------- yırtık koliler
reset()
card = mat("Karton", (1, 1, 1), 0.9, img=cardboard_tex())
tape = mat("Bant", (0.75, 0.6, 0.35), 0.4)


def open_box(name, s, loc, rot_z, tilt=0.0, flaps=True, crushed=0.0):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.scale(bm, vec=Vector(s), verts=bm.verts)
    top = [f for f in bm.faces if f.normal.z > 0.9]
    bmesh.ops.delete(bm, geom=top, context='FACES')          # üstü açık
    if crushed:
        for v in bm.verts:
            if v.co.z > 0:
                v.co.x += crushed * s[0] * (0.5 if v.co.y > 0 else -0.3)
                v.co.z -= crushed * s[2] * 0.6
    bmesh.ops.translate(bm, vec=Vector((0, 0, s[2] / 2)), verts=bm.verts)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        ax = max(range(3), key=lambda k: abs(f.normal[k]))
        for lp in f.loops:
            c = lp.vert.co
            lp[uv].uv = ((c.y if ax == 0 else c.x) * 2.5, (c.z if ax != 2 else c.y) * 2.5)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    me.materials.append(card)
    sol = o.modifiers.new("k", 'SOLIDIFY'); sol.thickness = 0.006
    o.location = loc; o.rotation_euler = (tilt, 0, rot_z)
    if flaps:
        for sx in (-1, 1):
            f = box(name + "Kapak", (s[0] * 0.98, s[1] * 0.5, 0.004), (0, 0, 0), card)
            f.parent = o
            f.location = (0, sx * s[1] * 0.75, s[2] - (0.02 if crushed else 0) + 0.03)
            f.rotation_euler = (sx * math.radians(random.uniform(95, 140)), 0, 0)
    return o


open_box("Koli1", (0.5, 0.4, 0.38), (0, 0, 0), 0.2)
open_box("Koli2", (0.42, 0.34, 0.3), (0.55, 0.1, 0.0), -0.5, 0.0, True, 0.35)
b3 = open_box("Koli3", (0.38, 0.3, 0.28), (-0.35, -0.42, 0.15), 1.1, math.radians(80), False)
box("Bant", (0.42, 0.05, 0.003), (0.0, 0.0, 0.381), tape, (0, 0, 0.2))
for i in range(4):
    blob("Kagit", (0.05, 0.045, 0.04), (random.uniform(-0.5, 0.7), random.uniform(-0.6, 0.4), 0.035), mat("Kagit%d" % i, (0.88, 0.86, 0.8), 0.9), 0.45, 2, 40 + i)
for o in list(bpy.context.scene.objects):
    bpy.context.view_layer.objects.active = o
    for md in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=md.name)
export(os.path.join(PROPS, "kirik_koliler.glb"))

# ------------------------------------------------------------- boya seti
reset()
lp = os.path.join(TEX, "boya_etiket.png")
im = Image.new("RGB", (512, 256), (245, 236, 214)); d = ImageDraw.Draw(im)
d.rectangle((0, 0, 512, 60), fill=(30, 110, 120)); d.rectangle((0, 196, 512, 256), fill=(30, 110, 120))
f1 = ImageFont.truetype(F, 54); f2 = ImageFont.truetype(F, 28)
d.text((150, 75), "EGE BOYA", font=f1, fill=(30, 40, 50)); d.text((140, 140), "İç Cephe · Krem · 7,5 L", font=f2, fill=(60, 60, 60))
d.ellipse((40, 80, 120, 160), fill=(240, 225, 190), outline=(30, 40, 50), width=4)
im.save(lp)
label = mat("Etiket", (1, 1, 1), 0.5, img=lp)
metal = mat("Teneke", (0.78, 0.78, 0.8), 0.3, 1.0)
paint = mat("KremBoya", (0.93, 0.86, 0.72), 0.25)
grey = mat("GriPlastik", (0.45, 0.46, 0.48), 0.55)
roller = mat("Rulo", (0.95, 0.92, 0.85), 0.95)
cloth = mat("Branda", (0.85, 0.85, 0.8), 0.95)
bpy.ops.mesh.primitive_cylinder_add(radius=0.13, depth=0.24, vertices=40, location=(0, 0, 0.12))
can = bpy.context.active_object; can.name = "Kova"; finish(can, metal)
bpy.ops.mesh.primitive_cylinder_add(radius=0.1305, depth=0.15, vertices=40, location=(0, 0, 0.12))
lab = bpy.context.active_object; lab.name = "Etiket"; finish(lab, label)
bpy.ops.mesh.primitive_cylinder_add(radius=0.12, depth=0.004, vertices=40, location=(0, 0, 0.241))
finish(bpy.context.active_object, paint)
bpy.ops.mesh.primitive_torus_add(major_radius=0.13, minor_radius=0.004, location=(0, 0, 0.25), rotation=(math.radians(90), 0, 0))
h = bpy.context.active_object; h.name = "Sap"; finish(h, metal)
# tekne + rulo
box("Tekne", (0.32, 0.26, 0.05), (0.38, -0.05, 0.025), grey)
box("TekneBoya", (0.26, 0.15, 0.004), (0.38, -0.02, 0.048), paint)
bpy.ops.mesh.primitive_cylinder_add(radius=0.035, depth=0.23, location=(0.38, -0.1, 0.09), rotation=(0, math.radians(90), 0))
finish(bpy.context.active_object, roller)
bpy.ops.mesh.primitive_cylinder_add(radius=0.008, depth=0.42, location=(0.38, 0.12, 0.14), rotation=(math.radians(62), 0, 0))
finish(bpy.context.active_object, mat("Tutamak", (0.85, 0.3, 0.1), 0.5))
bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0.15, 0.0, 0.002))
br = bpy.context.active_object; br.name = "Branda"; br.scale = (1.0, 0.7, 1); finish(br, cloth, False)
export(os.path.join(PROPS, "boya_seti.glb"))

# ------------------------------------------------------------- sigorta kutusu (duvarda)
reset()
body = mat("SigortaGovde", (0.72, 0.73, 0.72), 0.45, 0.6)
dark = mat("Ic", (0.12, 0.12, 0.13), 0.6)
brk = mat("Salter", (0.95, 0.95, 0.93), 0.4)
red = mat("Kirmizi", (0.8, 0.1, 0.08), 0.4)
box("Kutu", (0.42, 0.11, 0.55), (0, -0.055, 1.5), body)
box("IcPanel", (0.38, 0.005, 0.5), (0, -0.112, 1.5), dark)
for row in range(2):
    for i in range(6):
        box("Salter", (0.045, 0.03, 0.08), (-0.14 + i * 0.056, -0.125, 1.6 - row * 0.2), red if (row == 0 and i == 2) else brk)
door = box("Kapak", (0.42, 0.012, 0.55), (0, 0, 0), body)
door.location = (-0.21 - 0.2, -0.12 - 0.12, 1.5)
door.rotation_euler = (0, 0, math.radians(-60))
box("Uyari", (0.08, 0.004, 0.07), (0, -0.113, 1.79), mat("Sari", (0.95, 0.8, 0.1), 0.4))
export(os.path.join(PROPS, "sigorta_kutusu.glb"))
