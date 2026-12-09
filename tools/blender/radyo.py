# Dükkân radyosu: retro masa radyosu. Köşeleri yuvarlatılmış ceviz gövde, krem ön panel,
# delikli metal hoparlör ızgarası, cam kadranlı frekans göstergesi (kanal ibresi), iki tırtıllı
# düğme, deri taşıma sapı ve teleskopik anten. Kutu parça yok; tüm kenarlar pahlı/yuvarlak.
# Çıktı: assets/models/props/radyo.glb (orijin taban ortası, ön yüz Godot +Z)
# Çalıştırma: python3 tools/blender/radyo.py <proje kökü>
import bpy, bmesh, sys, os, math
from mathutils import Vector

ROOT = sys.argv[-1]
OUT = os.path.join(ROOT, "assets", "models", "props")
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def mat(name, col, rough, metal=0.0, emit=None):
    m = bpy.data.materials.new(name)
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = 1.5
    return m


WOOD = mat("M_ceviz", (0.17, 0.075, 0.03), 0.4)
CREAM = mat("M_krem", (0.86, 0.80, 0.66), 0.55)
GRILL = mat("M_izgara", (0.62, 0.58, 0.5), 0.35, 0.8)
CHROME = mat("M_krom", (0.85, 0.85, 0.86), 0.15, 1.0)
KNOB = mat("M_dugme", (0.12, 0.09, 0.07), 0.4)
DIAL = mat("M_kadran", (0.95, 0.83, 0.5), 0.3, 0.0, (1.0, 0.75, 0.35))
NEEDLE = mat("M_ibre", (0.8, 0.1, 0.08), 0.4)
HOLE = mat("M_delik", (0.02, 0.018, 0.015), 0.9)
LEATHER = mat("M_deri", (0.22, 0.12, 0.07), 0.65)


def link(name, bm, m):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    me.materials.append(m)
    return o


def rbox(name, size, loc, m, bev, seg=4):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bev, segments=seg, affect="EDGES", profile=0.5)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    return link(name, bm, m)


def cyl(name, r, h, loc, m, axis="Y", seg=32, bev=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=h)
    if bev > 0:
        edges = [e for e in bm.edges if e.is_boundary or len(e.link_faces) == 2 and abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
        bmesh.ops.bevel(bm, geom=edges, offset=bev, segments=2, affect="EDGES")
    rot = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
    from mathutils import Euler
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Euler(rot).to_matrix())
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    return link(name, bm, m)


W, D, H = 0.30, 0.13, 0.18
# gövde (ceviz) ve ön panel (krem); ön yüz Blender -Y
rbox("govde", (W, D, H), (0, 0, H / 2), WOOD, 0.022, 5)
rbox("on_panel", (W - 0.03, 0.006, H - 0.03), (0, -D / 2 - 0.001, H / 2), CREAM, 0.004, 3)
# hoparlör ızgarası: krom çerçeve + delikli plaka (küçük çukurlar)
cyl("izgara_cerceve", 0.058, 0.008, (-0.065, -D / 2 - 0.004, H / 2), CHROME, "Y", 48)
grill = cyl("izgara", 0.052, 0.006, (-0.065, -D / 2 - 0.007, H / 2), GRILL, "Y", 48)
for ring, n in ((0.0, 1), (0.014, 8), (0.028, 14), (0.042, 20)):
    for k in range(n):
        a = 2 * math.pi * k / n
        cyl("delik", 0.0042, 0.004, (-0.065 + ring * math.cos(a), -D / 2 - 0.0082, H / 2 + ring * math.sin(a)), HOLE, "Y", 10)
# kadran: kehribar ışıklı cam + çizgiler + kırmızı ibre
rbox("kadran", (0.11, 0.006, 0.045), (0.07, -D / 2 - 0.004, H / 2 + 0.03), DIAL, 0.004, 3)
for i in range(9):
    rbox("cizgi", (0.0012, 0.002, 0.012 if i % 2 == 0 else 0.007), (0.025 + i * 0.011, -D / 2 - 0.0075, H / 2 + 0.03), KNOB, 0.0003, 1)
rbox("ibre", (0.0018, 0.003, 0.036), (0.055, -D / 2 - 0.0085, H / 2 + 0.03), NEEDLE, 0.0005, 1)
# iki tırtıllı düğme
for x in (0.045, 0.098):
    cyl("dugme", 0.014, 0.016, (x, -D / 2 - 0.011, H / 2 - 0.035), KNOB, "Y", 24, 0.002)
    for k in range(12):
        a = 2 * math.pi * k / 12
        rbox("tirtil", (0.002, 0.014, 0.003), (x + 0.0145 * math.cos(a), -D / 2 - 0.011, H / 2 - 0.035 + 0.0145 * math.sin(a)), KNOB, 0.0005, 1)
    cyl("dugme_kapak", 0.009, 0.003, (x, -D / 2 - 0.0195, H / 2 - 0.035), CHROME, "Y", 24)
# taşıma sapı: üstte kavisli deri kayış (boru) ve krom tutturucular
pts = [Vector((-0.1 + 0.2 * t, 0, H + 0.004 + 0.045 * math.sin(math.pi * t))) for t in [i / 16 for i in range(17)]]
bm = bmesh.new()
rings = []
for i, p in enumerate(pts):
    tg = (pts[min(i + 1, 16)] - pts[max(i - 1, 0)]).normalized()
    n = Vector((0, 1, 0))
    b2 = tg.cross(n)
    rings.append([bm.verts.new(p + (n * math.cos(2 * math.pi * k / 10) * 0.009 + b2 * math.sin(2 * math.pi * k / 10) * 0.004)) for k in range(10)])
for i in range(16):
    for k in range(10):
        bm.faces.new((rings[i][k], rings[i][(k + 1) % 10], rings[i + 1][(k + 1) % 10], rings[i + 1][k]))
link("sap", bm, LEATHER)
for x in (-0.1, 0.1):
    cyl("sap_tutucu", 0.008, 0.01, (x, 0, H + 0.002), CHROME, "Z", 16)
# teleskopik anten (arka sağ, hafif eğik)
for i, (r, h) in enumerate(((0.004, 0.09), (0.003, 0.08), (0.002, 0.07))):
    z0 = H + sum(x[1] for x in ((0.004, 0.09), (0.003, 0.08), (0.002, 0.07))[:i])
    a = cyl("anten_%d" % i, r, h, (0, 0, h / 2), CHROME, "Z", 12)
    a.location = (0.11 + 0.18 * (z0 - H) * 0.25, D / 2 - 0.02, z0)
    a.rotation_euler = (0, math.radians(14), 0)
lathe_tip = cyl("anten_uc", 0.004, 0.006, (0, 0, 0), CHROME, "Z", 12)
lathe_tip.location = (0.11 + 0.24 * math.sin(math.radians(14)), D / 2 - 0.02, H + 0.24 * math.cos(math.radians(14)))
# lastik ayaklar
for x in (-0.11, 0.11):
    for y in (-0.04, 0.04):
        cyl("ayak", 0.009, 0.006, (x, y, 0.003), KNOB, "Z", 16)
bpy.context.view_layer.update()
for o in sc.objects:
    if o.type == "MESH" and o.name.startswith("govde"):
        pass
# taban sıfıra otursun: tüm nesneleri 0.006 yukarı al (ayaklar zeminde)
for o in sc.objects:
    o.location.z += 0.006 if not o.name.startswith("ayak") else 0.0
glb = os.path.join(OUT, "radyo.glb")
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_yup=True, export_apply=True)
print("@@JSON@@", {"objects": len(sc.objects), "polys": sum(len(o.data.polygons) for o in sc.objects), "kb": os.path.getsize(glb) // 1024})
