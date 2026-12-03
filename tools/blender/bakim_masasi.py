# Bakım (grooming) masası: hidrolik körüklü ayak, oval taban, kenarları yuvarlatılmış tabla ve
# kaymaz kauçuk kaplama, paslanmaz çelik tabla çerçevesi, kavisli çelik tutma kolu ve kırmızı tasma
# halkası. Gerçek profesyonel bakım masalarına benzer; köşeli kutu parça yok.
# Çıktı: assets/models/bakim/bakim_masasi.glb (orijin zemin ortası, müşteri tarafı Godot +Z)
# Çalıştırma: python3 tools/blender/bakim_masasi.py <proje kökü>
import bpy, bmesh, sys, os, math
from mathutils import Vector

ROOT = sys.argv[-1]
OUT = os.path.join(ROOT, "assets", "models", "bakim")
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def mat(name, col, rough, metal=0.0):
    m = bpy.data.materials.new(name)
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


STEEL = mat("M_celik", (0.78, 0.79, 0.8), 0.22, 1.0)
RUBBER = mat("M_kaucuk", (0.12, 0.2, 0.26), 0.85)
BASE = mat("M_taban", (0.08, 0.085, 0.09), 0.45, 0.6)
BELLOWS = mat("M_koruk", (0.05, 0.05, 0.055), 0.7)
RED = mat("M_tasma", (0.75, 0.08, 0.08), 0.55)
GRIP = mat("M_tutamak", (0.06, 0.06, 0.06), 0.6)


def obj(name, bm, m, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = smooth
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    me.materials.append(m)
    return o


def rounded_slab(name, w, d, t, r, z, m, bev=0.008):
    """yuvarlak köşeli dikdörtgen levha (köşe yarıçapı r), kenarları pahlı"""
    bm = bmesh.new()
    pts = []
    for cx, cy, a0 in ((w / 2 - r, d / 2 - r, 0), (-w / 2 + r, d / 2 - r, 90), (-w / 2 + r, -d / 2 + r, 180), (w / 2 - r, -d / 2 + r, 270)):
        for k in range(9):
            a = math.radians(a0 + k * 90 / 8)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    bot = [bm.verts.new((x, y, z)) for x, y in pts]
    top = [bm.verts.new((x, y, z + t)) for x, y in pts]
    n = len(pts)
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    for i in range(n):
        bm.faces.new((bot[i], bot[(i + 1) % n], top[(i + 1) % n], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    edges = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
    bmesh.ops.bevel(bm, geom=edges, offset=bev, segments=3, affect="EDGES", profile=0.5)
    return obj(name, bm, m)


def lathe(name, profile, m, seg=40):
    """(yarıçap, z) profilini Z ekseni etrafında döndürür"""
    bm = bmesh.new()
    rings = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        rings.append([bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for r, z in profile])
    for i in range(seg):
        r0, r1 = rings[i], rings[(i + 1) % seg]
        for j in range(len(profile) - 1):
            bm.faces.new((r0[j], r1[j], r1[j + 1], r0[j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj(name, bm, m)


def tube(name, pts, radius, m, seg=16):
    """noktalar boyunca boru (Catmull-Rom yumuşatmalı)"""
    def cr(p0, p1, p2, p3, t):
        return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t)
    P = [Vector(p) for p in pts]
    P = [P[0]] + P + [P[-1]]
    path = []
    for i in range(1, len(P) - 2):
        for k in range(10):
            path.append(cr(P[i - 1], P[i], P[i + 1], P[i + 2], k / 10))
    path.append(P[-2])
    bm = bmesh.new()
    rings = []
    prev_n = Vector((1, 0, 0))
    for i, p in enumerate(path):
        tg = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        n = (prev_n - tg * prev_n.dot(tg))
        if n.length < 1e-4:
            n = tg.orthogonal()
        n.normalize()
        prev_n = n
        b = tg.cross(n)
        rings.append([bm.verts.new(p + (n * math.cos(2 * math.pi * k / seg) + b * math.sin(2 * math.pi * k / seg)) * radius) for k in range(seg)])
    for i in range(len(rings) - 1):
        for k in range(seg):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % seg], rings[i + 1][(k + 1) % seg], rings[i + 1][k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj(name, bm, m)


TOP_Z = 0.80
W, D = 1.05, 0.60
# oval taban (yuvarlak kenarlı, basık)
base_prof = [(0.0, 0.0), (0.28, 0.0), (0.31, 0.012), (0.315, 0.03), (0.30, 0.045), (0.12, 0.06), (0.11, 0.075), (0.0, 0.075)]
b = lathe("taban", base_prof, BASE)
b.scale = (1.0, 0.72, 1.0)
# hidrolik silindir + körük
lathe("silindir_alt", [(0.0, 0.07), (0.075, 0.07), (0.075, 0.30), (0.07, 0.31), (0.0, 0.31)], STEEL)
kor = []
z = 0.31
for i in range(9):
    kor += [(0.085, z), (0.062, z + 0.022)]
    z += 0.044
kor = [(0.0, 0.31)] + kor + [(0.07, z), (0.0, z)]
lathe("koruk", kor, BELLOWS)
lathe("silindir_ust", [(0.0, z), (0.055, z), (0.055, TOP_Z - 0.06), (0.16, TOP_Z - 0.045), (0.16, TOP_Z - 0.03), (0.0, TOP_Z - 0.03)], STEEL)
# pedal (yuvarlak uçlu)
tube("pedal", [(0.0, -0.12, 0.05), (0.0, -0.33, 0.06), (0.0, -0.36, 0.07)], 0.018, STEEL)
lathe("pedal_bas", [(0.0, 0.0), (0.045, 0.0), (0.05, 0.012), (0.045, 0.024), (0.0, 0.026)], GRIP).location = (0, -0.37, 0.055)
# tabla: çelik alt levha + kauçuk kaplama
rounded_slab("tabla", W, D, 0.03, 0.07, TOP_Z - 0.03, STEEL, 0.006)
rounded_slab("kaucuk", W - 0.03, D - 0.03, 0.012, 0.06, TOP_Z, RUBBER, 0.005)
# kauçukta kaymaz şeritler (ince kabartmalar)
for i in range(11):
    y = -D / 2 + 0.06 + i * (D - 0.12) / 10
    tube("serit_%d" % i, [(-W / 2 + 0.07, y, TOP_Z + 0.012), (W / 2 - 0.07, y, TOP_Z + 0.012)], 0.0025, RUBBER, 6)
# tabla çevresinde çelik boru çerçeve (tutamak)
ring = []
r = 0.08
for cx, cy, a0 in ((W / 2 - r + 0.01, D / 2 - r + 0.01, 0), (-W / 2 + r - 0.01, D / 2 - r + 0.01, 90), (-W / 2 + r - 0.01, -D / 2 + r - 0.01, 180), (W / 2 - r + 0.01, -D / 2 + r - 0.01, 270)):
    for k in range(5):
        a = math.radians(a0 + k * 90 / 4)
        ring.append((cx + r * math.cos(a), cy + r * math.sin(a), TOP_Z - 0.015))
ring.append(ring[0])
tube("cerceve", ring, 0.011, STEEL, 10)
# tutma kolu: arka kenardan yükselir, öne kavis yapar
ax = W / 2 - 0.12
arm = [(ax, D / 2 - 0.05, TOP_Z - 0.02), (ax, D / 2 - 0.05, TOP_Z + 0.55), (ax, D / 2 - 0.08, TOP_Z + 0.78),
       (ax, D / 2 - 0.25, TOP_Z + 0.86), (ax, 0.02, TOP_Z + 0.86)]
tube("kol", arm, 0.016, STEEL, 14)
lathe("kol_kelepce", [(0.0, -0.05), (0.03, -0.05), (0.034, -0.04), (0.034, 0.04), (0.03, 0.05), (0.0, 0.05)], GRIP).location = (ax, D / 2 - 0.05, TOP_Z + 0.02)
# kol ucundan sarkan tasma: kısa kayış + halka
tube("tasma_kayis", [(ax, 0.03, TOP_Z + 0.84), (ax, 0.03, TOP_Z + 0.62)], 0.006, RED, 8)
bm = bmesh.new()
bmesh.ops.create_circle(bm, segments=1, radius=0.1)
bm.free()
loop = []
for k in range(25):
    a = 2 * math.pi * k / 24
    loop.append((ax + 0.075 * math.sin(a), 0.03, TOP_Z + 0.545 + 0.075 * math.cos(a)))
tube("tasma_halka", loop, 0.007, RED, 8)

# Godot ileri yönü: müşteri tarafı Blender -Y (Godot +Z). Tutma kolu arkada (+Y).
glb = os.path.join(OUT, "bakim_masasi.glb")
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_yup=True, export_apply=True)
tris = sum(len(o.data.polygons) for o in sc.objects)
print("@@JSON@@", {"objects": len(sc.objects), "polys": tris, "kb": os.path.getsize(glb) // 1024})
