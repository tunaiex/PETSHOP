# Noel ağacını süsler: renkli metal toplar, tepe yıldızı, dipte hediye paketleri ve ağaç minderi.
# Işık ampullerinin yerleri JSON olarak yazılır; Godot'ta MultiMesh ile yanıp söner (ucuz).
# Girdi: noel_agaci_seyrelt.py çıktısı (.blend). Kullanım:
#   python3 -I tools/blender/noel_agaci_susle.py <agac.blend> <cikti.glb> <isiklar.json>
import bpy, bmesh, sys, math, random, json
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
src, out, out_json = sys.argv[-3], sys.argv[-2], sys.argv[-1]
random.seed(7)
bpy.ops.wm.open_mainfile(filepath=src)
sc = bpy.context.scene
tree = [o for o in sc.objects if o.type == 'MESH' and o.name != "dolgu"][0]
fill = sc.objects.get("dolgu")
TARGET_H = 3.1
bb = [tree.matrix_world @ Vector(c) for c in tree.bound_box]
lo = Vector([min(v[i] for v in bb) for i in range(3)]); hi = Vector([max(v[i] for v in bb) for i in range(3)])
k = TARGET_H / (hi.z - lo.z)
cx, cy = (lo.x + hi.x) / 2, (lo.y + hi.y) / 2
for o in [tree, fill]:
    o.location -= Vector((cx, cy, lo.z))
    bpy.context.view_layer.update()
    o.select_set(True)
bpy.context.view_layer.objects.active = tree
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in [tree, fill]:
    for v in o.data.vertices:
        v.co *= k
H = TARGET_H
R = max(hi.x - lo.x, hi.y - lo.y) * 0.5 * k
dg = bpy.context.evaluated_depsgraph_get()
bvh = BVHTree.FromObject(tree, dg)

def mat(n, col, r, m=0.0, emit=0.0):
    t = bpy.data.materials.new(n); t.use_nodes = True; b = t.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = emit
    return t

objs = []
def add(name, bm, m):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.materials.append(m); o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); objs.append(o); return o

# Yüzeyde nokta: dışarıdan eksene doğru ışın at, ilk iğneye çarpan yerin biraz içi
def surface_point(z, ang, inset):
    rr = R * 1.3
    org = Vector((math.cos(ang) * rr, math.sin(ang) * rr, z))
    d = Vector((-math.cos(ang), -math.sin(ang), 0))
    hit = bvh.ray_cast(org, d, rr)
    if hit[0] is None:
        return None
    return hit[0] - d * (-inset)

# --- Toplar
cols = [("Kirmizi", (0.6, 0.02, 0.03), 0.25, 0.6), ("Altin", (0.85, 0.6, 0.2), 0.22, 1.0), ("Gumus", (0.85, 0.86, 0.88), 0.18, 1.0),
        ("Lacivert", (0.03, 0.08, 0.35), 0.25, 0.6), ("Bordo", (0.35, 0.02, 0.06), 0.3, 0.5)]
mats = {c[0]: mat("Top" + c[0], c[1], c[2], c[3]) for c in cols}
cap_m = mat("TopKapak", (0.8, 0.65, 0.3), 0.3, 1.0)
for c in cols:
    bm = bmesh.new()
    n = 0
    for i in range(14):
        z = random.uniform(0.35, H * 0.86)
        p = surface_point(z, random.uniform(0, math.tau), 0.06)
        if p is None:
            continue
        r = random.uniform(0.045, 0.07)
        res = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=7, radius=r)
        bmesh.ops.translate(bm, vec=p, verts=res["verts"])
        n += 1
    add("Toplar" + c[0], bm, mats[c[0]])
# --- Tepe yıldızı (5 kollu, kalın)
bm = bmesh.new()
pts = []
for i in range(10):
    a = math.pi / 2 + i * math.pi / 5
    r = 0.17 if i % 2 == 0 else 0.07
    pts.append((math.cos(a) * r, 0.0, math.sin(a) * r))
top = Vector((0, 0, H - 0.04))
fr = [bm.verts.new(top + Vector(p) + Vector((0, -0.025, 0))) for p in pts]
bk = [bm.verts.new(top + Vector(p) + Vector((0, 0.025, 0))) for p in pts]
cf = bm.verts.new(top + Vector((0, -0.045, 0))); cb = bm.verts.new(top + Vector((0, 0.045, 0)))
for i in range(10):
    j = (i + 1) % 10
    bm.faces.new((cf, fr[i], fr[j])); bm.faces.new((cb, bk[j], bk[i])); bm.faces.new((fr[i], bk[i], bk[j], fr[j]))
add("Yildiz", bm, mat("NoelYildiz", (1.0, 0.8, 0.35), 0.25, 1.0, 3.0))
# --- Ağaç minderi (kırmızı keçe) ve hediye kutuları
bm = bmesh.new(); bmesh.ops.create_circle(bm, cap_ends=True, segments=32, radius=R * 0.75)
add("Minder", bm, mat("Minder", (0.45, 0.04, 0.05), 0.95))
objs[-1].location.z = 0.008
gifts = [((0.55, 0.35), 0.38, (0.75, 0.05, 0.06), (0.95, 0.85, 0.5)), ((-0.5, 0.45), 0.3, (0.05, 0.3, 0.15), (0.9, 0.1, 0.1)),
         ((0.1, 0.72), 0.24, (0.92, 0.9, 0.86), (0.75, 0.05, 0.06)), ((-0.15, -0.6), 0.34, (0.1, 0.2, 0.55), (0.95, 0.8, 0.3))]
for (gx, gy), s, c1, c2 in gifts:
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(s, s * 0.85, s * 0.8), verts=bm.verts)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.008, segments=1, affect='EDGES')
    bmesh.ops.translate(bm, vec=(gx, gy, s * 0.4), verts=bm.verts)
    add("Hediye", bm, mat("Hediye", c1, 0.6))
    for axis in (0, 1):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
        sz = (s + 0.01, 0.05, s * 0.8 + 0.01) if axis == 0 else (0.05, s * 0.85 + 0.01, s * 0.8 + 0.01)
        bmesh.ops.scale(bm, vec=sz, verts=bm.verts); bmesh.ops.translate(bm, vec=(gx, gy, s * 0.4), verts=bm.verts)
        add("Kurdele", bm, mat("Kurdele", c2, 0.35, 0.3))
# --- Işık ampullerinin yerleri: ağacın etrafında 5 tur sarmal
lights = []
N = 150
for i in range(N):
    t = i / N
    z = 0.3 + t * (H * 0.9 - 0.3)
    ang = t * 5.0 * math.tau
    p = surface_point(z, ang, 0.03)
    if p is not None:
        lights.append([round(p.x, 3), round(p.z, 3), round(-p.y, 3)])  # Godot: Y yukarı, -Z ileri
json.dump(lights, open(out_json, "w"))
print("LIGHTS", len(lights), "R", R)
# Dışa aktar
for o in sc.objects:
    o.select_set(o.type == 'MESH')
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
tot = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in sc.objects if o.type == 'MESH')
print("OK tris", tot)
