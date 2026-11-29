# Camlı kedi-köpek bölmesi (1,38 x 1,15 x 1,95 m) ve avlu çiti (2,4 x 1,8 m). Ön yüz Blender -Y = Godot +Z.
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix
OUT = sys.argv[-1]
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, col, r, m=0.0, alpha=1.0):
    t = bpy.data.materials.new(n); t.use_nodes = True; b = t.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha; t.surface_render_method = 'BLENDED'
    return t
objs = []
def box(name, size, loc, m, bev=0.003):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bev > 0: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bev, min(size) * 0.45), segments=2, affect='EDGES', profile=0.5)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.materials.append(m); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); o.location = loc; objs.append(o); return o
def tube(name, a, b, r, m, seg=8):
    a, b = Vector(a), Vector(b); bm = bmesh.new()
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=(b - a).length)
    q = Vector((0, 0, 1)).rotation_difference((b - a).normalized())
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4(), verts=res["verts"])
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.materials.append(m); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); objs.append(o); return o
def join_export(name, path):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join()
    ob = bpy.context.active_object; ob.name = name
    bpy.ops.object.shade_auto_smooth(angle=math.radians(35))
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
    print("OK", name, sum(len(p.vertices) - 2 for p in ob.data.polygons))

# ---------------- Bölme
reset(); objs.clear()
W, D, H = 1.38, 1.15, 1.95
FRONT = -D / 2
steel = mat("Paslanmaz", (0.78, 0.79, 0.8), 0.28, 1.0)
panel = mat("BeyazPanel", (0.9, 0.91, 0.9), 0.45)
floor = mat("EpoksiZemin", (0.62, 0.66, 0.68), 0.35)
glass = mat("Cam", (0.86, 0.93, 0.95), 0.03, 0.0, 0.16)
rubber = mat("Lastik", (0.05, 0.05, 0.05), 0.8)
plate = mat("Etiket", (0.97, 0.97, 0.95), 0.6)
# Zemin (5 cm yükseltilmiş) ve yan bölmeler
box("Zemin", (W - 0.06, D, 0.05), (0, 0, 0.025), floor, 0.004)
for sx in (-1, 1):
    box("Yan", (0.03, D, H), (sx * (W / 2 - 0.015), 0, H / 2), panel, 0.004)
    box("YanKenar", (0.036, 0.03, H), (sx * (W / 2 - 0.015), FRONT + 0.015, H / 2), steel, 0.004)
box("Arka", (W - 0.06, 0.02, H), (0, D / 2 - 0.01, H / 2), panel, 0.0)
# Ön çerçeve: alt eşik, cam üst rayı, üst ray, kapı dikmeleri
box("Esik", (W - 0.06, 0.05, 0.08), (0, FRONT + 0.025, 0.04), steel, 0.004)
box("CamUst", (W - 0.06, 0.04, 0.03), (0, FRONT + 0.02, 1.02), steel, 0.004)
box("UstRay", (W - 0.06, 0.05, 0.05), (0, FRONT + 0.025, H - 0.025), steel, 0.004)
box("Cam", (W - 0.08, 0.008, 0.94), (0, FRONT + 0.02, 0.55), glass, 0.0)
for x in (-0.22, 0.22):
    box("KapiDikme", (0.03, 0.03, H - 0.1), (x, FRONT + 0.018, H / 2), steel, 0.004)
# Üst kısım: dikey paslanmaz çubuklar (nefes alsın)
n = 22
for i in range(n):
    x = -W / 2 + 0.06 + (W - 0.12) * i / (n - 1)
    tube("Cubuk", (x, FRONT + 0.02, 1.035), (x, FRONT + 0.02, H - 0.05), 0.005, steel, 6)
box("OrtaCubuk", (W - 0.06, 0.012, 0.012), (0, FRONT + 0.02, 1.48), steel, 0.002)
# Kapı kolu ve sürgü, isim/fiyat etiketi plakası (yazıyı oyun koyar)
box("Kol", (0.02, 0.03, 0.16), (0.19, FRONT - 0.005, 1.15), rubber, 0.006)
box("Plaka", (0.42, 0.008, 0.12), (0, FRONT - 0.002, 1.72), plate, 0.003)
box("PlakaCerceve", (0.44, 0.006, 0.14), (0, FRONT + 0.003, 1.72), steel, 0.002)
# Tavanda küçük LED panel
box("Led", (W * 0.5, D * 0.4, 0.015), (0, 0, H - 0.01), mat("Led", (1, 1, 1), 0.3), 0.003)
join_export("KediKopekBolme", OUT)

# ---------------- Avlu çiti (galvaniz, 2,4 m)
reset(); objs.clear()
galv = mat("Galvaniz", (0.66, 0.68, 0.7), 0.42, 1.0)
for x in (-1.2, 1.2):
    tube("Direk", (x, 0, 0), (x, 0, 1.85), 0.025, galv, 10)
for z in (0.1, 0.95, 1.8):
    tube("Ray", (-1.2, 0, z), (1.2, 0, z), 0.016, galv, 8)
for i in range(1, 30):
    x = -1.2 + 2.4 * i / 30
    tube("Tel", (x, 0, 0.1), (x, 0, 1.8), 0.0035, galv, 4)
join_export("AvluCiti", OUT.replace("kedi_kopek_bolme", "avlu_citi"))
