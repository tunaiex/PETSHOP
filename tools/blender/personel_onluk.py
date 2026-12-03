# Çalışan önlüğü: karakterin kendi gövdesinden üretilir, böylece vücuda tam oturur ve iskeletle
# birlikte hareket eder (gövde yüzlerinin ağırlıkları korunur).
#  - göğüs/karın: gövdenin ön yüzleri kopyalanır, 1 cm dışarı itilir, kalınlık verilir
#  - etek: belden dize düz panel; üst kısmı leğene, alt kısmı uyluklara ağırlıklı
#  - doku: lacivert keten, cep dikişi ve MY LITTLE PETSHOP logosu (PIL)
# Çalıştırma: python3 -I tools/blender/personel_onluk.py <karakter.glb> <çıktı.glb> <doku.png>
import bpy, bmesh, sys, math
from mathutils import Vector
from pathlib import Path
SRC, OUT, TEX = sys.argv[-3], sys.argv[-2], sys.argv[-1]

if not Path(TEX).is_file():
    from PIL import Image, ImageDraw, ImageFont
    # ---- doku
    W = H = 1024
    im = Image.new("RGB", (W, H), (28, 40, 58))
    d = ImageDraw.Draw(im)
    import random
    random.seed(3)
    px = im.load()
    for i in range(W * H // 5):
        x = random.randrange(W); y = random.randrange(H); k = random.randint(-6, 6)
        r, g, b = px[x, y]; px[x, y] = (r + k, g + k, b + k)
    for yy in range(0, H, 3):
        d.line((0, yy, W, yy), fill=(31, 44, 63))
    F = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
    if not Path(F).is_file():
        F = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
    f1 = ImageFont.truetype(F, 54); f2 = ImageFont.truetype(F, 34)
    # logo (göğüs bölgesi: v 0.20..0.35), cep (v 0.62..0.78)
    cx = W // 2
    for k in range(3):
        d.arc((cx - 60, 190 + k * 16, cx + 60, 250 + k * 16), 200, 340, fill=(232, 196, 120), width=7)
    t = "MY LITTLE"; tw = d.textlength(t, font=f1); d.text((cx - tw / 2, 270), t, font=f1, fill=(240, 226, 196))
    t = "PETSHOP"; tw = d.textlength(t, font=f2); d.text((cx - tw / 2, 335), t, font=f2, fill=(232, 196, 120))
    for x0 in (300, 540):
        d.rectangle((x0, 640, x0 + 184, 790), outline=(70, 88, 112), width=4)
        for x in range(x0 + 8, x0 + 184, 12):
            d.line((x, 646, x + 5, 646), fill=(200, 180, 140), width=2)
    d.rectangle((6, 6, W - 6, H - 6), outline=(200, 175, 120), width=8)
    im.save(TEX)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
sc = bpy.context.scene
arm = [o for o in sc.objects if o.type == 'ARMATURE'][0]
body = [o for o in sc.objects if o.type == 'MESH' and o.vertex_groups][0]
for o in list(sc.objects):
    if o.type == 'MESH' and o != body and not o.vertex_groups:
        bpy.data.objects.remove(o, do_unlink=True)
mw = body.matrix_world
verts = [mw @ v.co for v in body.data.vertices]
zmax = max(v.z for v in verts)
# Saçın çıkıntıları burundan daha uzun olabiliyor. Ön yönü ayak kemiğinden parmak kemiğine ölç.
def toe_direction(side):
    foot = arm.data.bones[f"Bip01 {side} Foot"]
    toe = arm.data.bones[f"Bip01 {side} Toe0"]
    return arm.matrix_world.to_3x3() @ (toe.head_local - foot.head_local)
toe_y = (toe_direction("L").y + toe_direction("R").y) * 0.5
FRONT = Vector((0, 1 if toe_y > 0 else -1, 0))
Hh = zmax
CHEST, WAIST, KNEE = Hh * 0.78, Hh * 0.56, Hh * 0.33
print("ön", FRONT, "boy", round(Hh, 2))

# ---- göğüs/karın: gövde yüzlerinden
bm = bmesh.new(); bm.from_mesh(body.data); bm.transform(mw)
bm.normal_update()
bm.faces.ensure_lookup_table()
keep = []
for f in bm.faces:
    c = f.calc_center_median()
    mat = body.data.materials[f.material_index].name if f.material_index < len(body.data.materials) else ""
    if "body" not in mat:
        continue
    if WAIST - 0.04 < c.z < CHEST and abs(c.x) < 0.17 and f.normal.dot(FRONT) > 0.25:
        keep.append(f)
dele = [f for f in bm.faces if f not in set(keep)]
bmesh.ops.delete(bm, geom=dele, context='FACES')
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
for v in bm.verts:
    v.co += v.normal * 0.012
uvl = bm.loops.layers.uv.verify()
for f in bm.faces:
    for lp in f.loops:
        co = lp.vert.co
        lp[uvl].uv = (0.5 - FRONT.y * co.x / 0.44, 1.0 - (CHEST - co.z) / (CHEST - KNEE) * 1.0)
bib_me = bpy.data.meshes.new("Onluk")
bm.to_mesh(bib_me); bm.free()
bib = bpy.data.objects.new("Onluk", bib_me); sc.collection.objects.link(bib)
# Ağırlıklar: aynı köşe sırası değişti; en yakın gövde köşesinden aktar (Data Transfer)
for g in body.vertex_groups:
    bib.vertex_groups.new(name=g.name)
dt = bib.modifiers.new("dt", 'DATA_TRANSFER'); dt.object = body
dt.use_vert_data = True; dt.data_types_verts = {'VGROUP_WEIGHTS'}; dt.vert_mapping = 'NEAREST'
bpy.context.view_layer.objects.active = bib; bib.select_set(True)
bpy.ops.object.datalayout_transfer(modifier="dt")
bpy.ops.object.modifier_apply(modifier="dt")

# ---- etek paneli: belden dize
bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap")
# Bel önündeki gövde derinliği
def front_depth(z):
    band = [v for v in verts if abs(v.z - z) < 0.03 and abs(v.x) < 0.15]
    return max(v.dot(FRONT) for v in band) if band else 0.12
NX, NZ = 8, 6
rows = []
for j in range(NZ + 1):
    t = j / NZ
    z = WAIST + 0.04 - t * (WAIST + 0.04 - KNEE)
    depth = front_depth(min(z, WAIST)) + 0.012 + 0.025 * t
    half = 0.165 + 0.035 * t
    row = []
    for i in range(NX + 1):
        s = -1 + 2 * i / NX
        x = s * half
        dpos = depth - 0.09 * s * s * (1 - 0.4 * t)
        row.append(bm.verts.new((x, FRONT.y * dpos, z)))
    rows.append(row)
for j in range(NZ):
    for i in range(NX):
        q = (rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i])
        f = bm.faces.new(q if FRONT.y < 0 else q[::-1])
        for lp in f.loops:
            co = lp.vert.co
            lp[uvl].uv = (0.5 - FRONT.y * co.x / 0.44, 1.0 - (CHEST - co.z) / (CHEST - KNEE))
sk_me = bpy.data.meshes.new("Etek"); bm.to_mesh(sk_me); bm.free()
skirt = bpy.data.objects.new("Etek", sk_me); sc.collection.objects.link(skirt)
names = {b.name for b in arm.data.bones}
def bone_x(n):
    b = arm.data.bones[n]; return (arm.matrix_world @ b.head_local).x
lx = bone_x("Bip01 L Thigh")
for n in ("Bip01 Pelvis", "Bip01 L Thigh", "Bip01 R Thigh"):
    skirt.vertex_groups.new(name=n)
# ---- etek kemikleri: üç zincir (sol, orta, sağ), ikişer kemik. Godot'da SpringBoneSimulator3D
# bunları yürürken/dönerken sallar (scripts/world/staff_apron_physics.gd)
CH = [("Etek_L", -0.11), ("Etek_M", 0.0), ("Etek_R", 0.11)]
MID = (WAIST + KNEE) / 2
inv = arm.matrix_world.inverted()
bpy.context.view_layer.objects.active = arm
arm.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
eb = arm.data.edit_bones
d0 = front_depth(WAIST) + 0.012
for nm, x in CH:
    curve = 0.09 * (x / 0.165) ** 2
    p0 = Vector((x, FRONT.y * (d0 - curve), WAIST))
    p1 = Vector((x, FRONT.y * (d0 + 0.012 - curve * 0.8), MID))
    p2 = Vector((x, FRONT.y * (d0 + 0.025 - curve * 0.6), KNEE))
    b1 = eb.new(nm + "1"); b1.head = inv @ p0; b1.tail = inv @ p1; b1.parent = eb["Bip01 Pelvis"]
    b2 = eb.new(nm + "2"); b2.head = inv @ p1; b2.tail = inv @ p2; b2.parent = b1; b2.use_connect = True
bpy.ops.object.mode_set(mode='OBJECT')
arm.select_set(False)
for nm, _x in CH:
    skirt.vertex_groups.new(name=nm + "1"); skirt.vertex_groups.new(name=nm + "2")
for v in sk_me.vertices:
    t = max(0.0, min(1.0, (WAIST - v.co.z) / (WAIST - KNEE)))
    side = "Bip01 L Thigh" if (v.co.x * lx) > 0 else "Bip01 R Thigh"
    leg = 0.3 * t * min(1.0, abs(v.co.x) / 0.08)           # bacağı biraz izler (içinden geçmesin)
    sw = min(1.0, t * 1.4) * (1.0 - leg)                     # sallanan kısım aşağı doğru artar
    pw = 1.0 - leg - sw
    f2 = max(0.0, min(1.0, (t - 0.35) / 0.5))
    hw = [max(0.0, 1.0 - abs(v.co.x - cx) / 0.11) for _n, cx in CH]
    hs = sum(hw) or 1.0
    skirt.vertex_groups["Bip01 Pelvis"].add([v.index], pw, 'REPLACE')
    skirt.vertex_groups[side].add([v.index], leg, 'REPLACE')
    for (nm, _cx), h in zip(CH, hw):
        if h > 0:
            skirt.vertex_groups[nm + "1"].add([v.index], sw * (1 - f2) * h / hs, 'REPLACE')
            skirt.vertex_groups[nm + "2"].add([v.index], sw * f2 * h / hs, 'REPLACE')

# ---- birleştir, malzeme, kalınlık, iskelete bağla
bpy.ops.object.select_all(action='DESELECT')
bib.select_set(True); skirt.select_set(True); bpy.context.view_layer.objects.active = bib
bpy.ops.object.join()
ap = bpy.context.active_object; ap.name = "Onluk"
m = bpy.data.materials.new("Onluk"); m.use_nodes = True
b = m.node_tree.nodes["Principled BSDF"]
tn = m.node_tree.nodes.new("ShaderNodeTexImage"); tn.image = bpy.data.images.load(TEX)
m.node_tree.links.new(tn.outputs["Color"], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.9
ap.data.materials.clear(); ap.data.materials.append(m)
so = ap.modifiers.new("kalinlik", 'SOLIDIFY'); so.thickness = 0.004; so.offset = 1.0
bpy.ops.object.modifier_apply(modifier="kalinlik")
for p in ap.data.polygons:
    p.use_smooth = True
ap.parent = arm
am = ap.modifiers.new("Armature", 'ARMATURE'); am.object = arm
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True,
                          export_skins=True, export_animations=False)
print("OK önlük", len(ap.data.polygons))
