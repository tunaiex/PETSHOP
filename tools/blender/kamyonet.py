# Kargo panelvanı (kısa şasi, hafif ticari): yan profil çokgeninden kalınlık verilerek gövde,
# yuvarlatılmış kenarlar, koyu camlar, sürgülü kapı ve arka kapı çizgileri, far/stop, ayna,
# tampon, plastik dodik, jantlı tekerlekler. Yan yüzde kurgusal "AegeanEats Lojistik" baskısı.
# Ön yön glTF +Z (Blender -Y). Ölçü: 4,4 x 1,85 x 1,9 m. Tekerlekler ayrı düğüm (dönsün diye).
# Çalıştırma: python3 -I tools/blender/kamyonet.py <çıktı.glb> <doku_klasörü>
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix
from PIL import Image, ImageDraw, ImageFont
OUT, TEX = sys.argv[-2], sys.argv[-1]
L, Wd, H = 4.4, 1.85, 1.9

# Yan baskı dokusu: beyaz gövde, alt şerit, logo
W2, H2 = 2048, 1024
im = Image.new("RGB", (W2, H2), (238, 240, 241))
d = ImageDraw.Draw(im)
d.rectangle((0, H2 * 0.78, W2, H2 * 0.86), fill=(16, 96, 92))
d.rectangle((0, H2 * 0.86, W2, H2 * 0.88), fill=(212, 170, 80))
F = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
f1 = ImageFont.truetype(F, 150); f2 = ImageFont.truetype(F, 70)
for k in range(3):
    d.arc((180, 330 + k * 40, 380, 450 + k * 40), 200, 340, fill=(16, 96, 92), width=22)
d.text((410, 330), "AegeanEats", font=f1, fill=(16, 96, 92))
d.text((420, 510), "LOJİSTİK · Mama ve Akvaryum", font=f2, fill=(60, 70, 72))
tex = os.path.join(TEX, "kamyonet_yan.png"); im.save(tex)

bpy.ops.wm.read_factory_settings(use_empty=True)
objs = []

def mat(n, col, r, m=0.0, emit=0.0, image=None):
    t = bpy.data.materials.new(n); t.use_nodes = True; b = t.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if emit:
        b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = emit
    if image:
        tn = t.node_tree.nodes.new("ShaderNodeTexImage"); tn.image = bpy.data.images.load(image)
        t.node_tree.links.new(tn.outputs["Color"], b.inputs["Base Color"])
    return t

paint = mat("BeyazBoya", (0.93, 0.94, 0.95), 0.28, 0.0, image=tex)
glass = mat("KoyuCam", (0.04, 0.05, 0.06), 0.05, 0.0)
plastic = mat("SiyahPlastik", (0.05, 0.05, 0.055), 0.6)
chrome = mat("Krom", (0.8, 0.8, 0.82), 0.2, 1.0)
tire = mat("Lastik", (0.03, 0.03, 0.03), 0.85)
head = mat("Far", (1.0, 0.97, 0.9), 0.1, 0.0, 2.0)
tail = mat("Stop", (0.8, 0.05, 0.04), 0.2, 0.0, 1.5)
orange = mat("Sinyal", (1.0, 0.5, 0.05), 0.3, 0.0, 0.5)

def add(name, bm, m, smooth=True):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = smooth
    me.materials.append(m); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); objs.append(o); return o

# Yan profil (y = boy ekseni, -Y ön; z yukarı). Burun alçak, ön cam eğik, düz yük bölmesi.
prof = [(-L/2, 0.32), (-L/2, 0.78), (-L/2 + 0.12, 0.95), (-L/2 + 0.55, 1.05), (-L/2 + 1.15, 1.78),
        (-L/2 + 1.45, H), (L/2 - 0.08, H), (L/2, H - 0.06), (L/2, 0.32)]
bm = bmesh.new()
front_v = [bm.verts.new((-Wd/2, y, z)) for y, z in prof]
back_v = [bm.verts.new((Wd/2, y, z)) for y, z in prof]
bm.faces.new(front_v); bm.faces.new(back_v[::-1])
n = len(prof)
for i in range(n):
    j = (i + 1) % n
    bm.faces.new((front_v[i], front_v[j], back_v[j], back_v[i]))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bmesh.ops.bevel(bm, geom=[e for e in bm.edges], offset=0.07, segments=3, affect='EDGES', profile=0.6)
uv = bm.loops.layers.uv.new("UV")
for f in bm.faces:
    for lp in f.loops:
        co = lp.vert.co
        if abs(f.normal.x) > 0.6:
            u = (co.y + L / 2) / L
            if f.normal.x < 0:
                u = 1 - u
            lp[uv].uv = (u, co.z / H)
        else:
            lp[uv].uv = (0.05, 0.6)
add("Govde", bm, paint)

def box(name, size, loc, m, bev=0.01, rot=None):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bev: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bev, min(size) * 0.45), segments=2, affect='EDGES')
    if rot: bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(rot[0], 3, rot[1]))
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return add(name, bm, m)

# Camlar: ön cam (eğik), yan ön camlar
ang = math.atan2(1.78 - 1.05, 1.15 - 0.55)
box("OnCam", (Wd - 0.18, 0.02, 0.82), (0, -L/2 + 0.86, 1.43), glass, 0.0, (-(math.pi/2 - ang), 'X'))
for sx in (-1, 1):
    box("YanCam", (0.02, 0.62, 0.48), (sx * (Wd/2 + 0.003), -L/2 + 1.42, 1.48), glass, 0.0)
    # Sürgülü kapı ve arka kapı çizgileri (ince koyu fitil)
    for yy in (-L/2 + 1.75, -L/2 + 2.85, L/2 - 0.02):
        box("Fitil", (0.012, 0.012, 1.3), (sx * (Wd/2 + 0.004), yy, 1.05), plastic, 0.0)
    # Ayna
    box("AynaKol", (0.16, 0.03, 0.03), (sx * (Wd/2 + 0.08), -L/2 + 1.2, 1.32), plastic, 0.005)
    box("Ayna", (0.05, 0.16, 0.22), (sx * (Wd/2 + 0.17), -L/2 + 1.2, 1.32), plastic, 0.02)
    # Kapı kolu
    box("Kol", (0.02, 0.14, 0.03), (sx * (Wd/2 + 0.01), -L/2 + 1.65, 1.08), chrome, 0.005)
    # Farlar, stoplar
    box("Far", (0.36, 0.04, 0.16), (sx * (Wd/2 - 0.28), -L/2 - 0.005, 0.86), head, 0.02)
    box("Sinyal", (0.1, 0.04, 0.08), (sx * (Wd/2 - 0.07), -L/2 + 0.02, 0.86), orange, 0.01)
    box("Stop", (0.08, 0.04, 0.42), (sx * (Wd/2 - 0.07), L/2 + 0.005, 1.0), tail, 0.01)
    # Dodik (alt kenar plastik)
    box("Dodik", (0.03, L - 1.2, 0.12), (sx * (Wd/2 + 0.005), 0.05, 0.38), plastic, 0.01)
# Tamponlar, ızgara, plaka
box("OnTampon", (Wd + 0.04, 0.16, 0.28), (0, -L/2 - 0.02, 0.45), plastic, 0.04)
box("ArkaTampon", (Wd + 0.04, 0.14, 0.2), (0, L/2 + 0.02, 0.42), plastic, 0.04)
box("Izgara", (0.9, 0.03, 0.18), (0, -L/2 - 0.01, 0.74), plastic, 0.01)
plate = mat("Plaka", (0.95, 0.95, 0.95), 0.4)
box("Plaka", (0.52, 0.02, 0.11), (0, -L/2 - 0.1, 0.48), plate, 0.005)
box("ArkaPlaka", (0.52, 0.02, 0.11), (0, L/2 + 0.09, 0.62), plate, 0.005)

body = objs[:]
# Tekerlekler (ayrı objeler)
wheels = []
for (sx, yy, nm) in [(-1, -L/2 + 0.78, "Teker_OnSol"), (1, -L/2 + 0.78, "Teker_OnSag"), (-1, L/2 - 0.72, "Teker_ArkaSol"), (1, L/2 - 0.72, "Teker_ArkaSag")]:
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.33, radius2=0.33, depth=0.22)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.04, segments=2, affect='EDGES')
    t = add(nm, bm, tire)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.2, radius2=0.2, depth=0.235)
    rim = add(nm + "_jant", bm, chrome)
    for o in (t, rim):
        o.rotation_euler = (0, math.pi / 2, 0)
        o.location = (sx * (Wd / 2 - 0.12), yy, 0.33)
    bpy.ops.object.select_all(action='DESELECT')
    t.select_set(True); rim.select_set(True); bpy.context.view_layer.objects.active = t
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.join()
    # dönme ekseni için orijin tekerlek merkezine
    bpy.context.scene.cursor.location = (sx * (Wd / 2 - 0.12), yy, 0.33)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    t.name = nm
    wheels.append(t)
    objs.remove(rim)
    # tekerlek yuvası (koyu)
# Gövdeyi birleştir
bpy.ops.object.select_all(action='DESELECT')
for o in body: o.select_set(True)
bpy.context.view_layer.objects.active = body[0]
bpy.ops.object.join()
body_obj = bpy.context.active_object; body_obj.name = "Kamyonet"
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True, export_apply=False)
tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.context.scene.objects if o.type == 'MESH')
print("OK kamyonet", tris)
