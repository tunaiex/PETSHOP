# Ev (yatak odası) mobilyaları: çift kişilik yatak, 2 komodin, 2 abajur, gardırop, perde, pencere çerçevesi, halı.
# Çalıştırma: python3 -I tools/blender/ev_mobilya.py <çıktı.glb>
# Ön yüz Blender -Y = Godot +Z. Yatak başı Blender +Y (duvara dayalı). Ölçüler metre.
import bpy, bmesh, math, sys, random
from mathutils import Vector, Matrix, noise
OUT = sys.argv[-1]
random.seed(4)
bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(n, col, r, m=0.0, emit=None):
    t = bpy.data.materials.new(n); t.use_nodes = True; b = t.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1); b.inputs["Emission Strength"].default_value = 1.0
    return t


groups = {}
def link(name, me, grp):
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    groups.setdefault(grp, []).append(o); return o


def box(name, size, loc, m, grp, bev=0.004, seg=2, sub=0):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bev > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bev, min(size) * 0.45), segments=seg, affect='EDGES', profile=0.5)
    if sub:
        bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=sub, use_grid_fill=True)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.materials.append(m); return link(name, me, grp)


def cyl(name, r1, r2, h, loc, m, grp, seg=24, caps=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, segments=seg, radius1=r1, radius2=r2, depth=h)
    bmesh.ops.translate(bm, vec=Vector(loc) + Vector((0, 0, h / 2)), verts=bm.verts)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.materials.append(m); return link(name, me, grp)


def soft(o, amount, scale, squash_top=0.0):
    """Kumaş: yumuşat ve gürültüyle kırışıklık ver."""
    me = o.data
    for v in me.vertices:
        p = o.matrix_world @ v.co if False else v.co
        n = noise.noise(Vector((p.x * scale, p.y * scale, p.z * scale)))
        v.co += v.normal * n * amount
    if squash_top:
        zs = [v.co.z for v in me.vertices]; zmax = max(zs)
        for v in me.vertices:
            v.co.z -= squash_top * max(0.0, (v.co.z - (zmax - 0.03))) * 4


walnut = mat("Ceviz", (0.23, 0.13, 0.07), 0.42)
oak = mat("MeseAcik", (0.62, 0.47, 0.32), 0.5)
white_lac = mat("BeyazLake", (0.88, 0.87, 0.84), 0.32)
fabric = mat("KumasGri", (0.36, 0.37, 0.4), 0.92)
sheet = mat("Carsaf", (0.9, 0.9, 0.88), 0.85)
duvet = mat("Nevresim", (0.55, 0.62, 0.66), 0.88)
throw = mat("Battaniye", (0.72, 0.48, 0.3), 0.95)
brass = mat("Pirinc", (0.78, 0.6, 0.32), 0.3, 1.0)
shade = mat("AbajurKumas", (0.93, 0.88, 0.78), 0.9, 0.0, (1.0, 0.8, 0.55))
ceramic = mat("Seramik", (0.2, 0.32, 0.36), 0.25)
curtain = mat("Perde", (0.78, 0.74, 0.66), 0.95)
rug = mat("Hali", (0.55, 0.22, 0.18), 1.0)
rug2 = mat("HaliDesen", (0.85, 0.76, 0.6), 1.0)
frame_m = mat("PencereCerceve", (0.93, 0.93, 0.92), 0.4)

# ---------------- Yatak (160 x 200, baş ucu +Y)
G = "yatak"
BW, BL = 1.66, 2.08
box("Kasa", (BW, BL, 0.26), (0, 0, 0.21), walnut, G, 0.01)
for sx in (-1, 1):
    for sy in (-1, 1):
        cyl("Ayak", 0.025, 0.02, 0.08, (sx * (BW / 2 - 0.08), sy * (BL / 2 - 0.08), 0.0), brass, G, 12)
# Baş tahtası: kapitoneli kumaş, ceviz çerçeve
box("BasCerceve", (BW + 0.1, 0.08, 1.12), (0, BL / 2 + 0.03, 0.56), walnut, G, 0.012)
hb = box("BasKumas", (BW - 0.04, 0.06, 0.62), (0, BL / 2 - 0.02, 0.76), fabric, G, 0.025, 2, 0)
for v in hb.data.vertices:
    if v.co.y < BL / 2 - 0.04:
        u = (v.co.x + BW / 2) / BW * 6.0; w = (v.co.z - 0.45) / 0.62 * 3.0
        v.co.y += 0.012 * (abs(math.sin(u * math.pi)) * abs(math.sin(w * math.pi)) - 0.5)
# Şilte, çarşaf, yorgan, battaniye, yastıklar
box("Silte", (BW - 0.08, BL - 0.1, 0.2), (0, -0.02, 0.44), sheet, G, 0.05, 2)
d = box("Yorgan", (BW - 0.02, 1.45, 0.07), (0, -0.33, 0.565), duvet, G, 0.03, 2, 3)
soft(d, 0.012, 7.0)
for v in d.data.vertices:          # kenarlardan sarkma
    if abs(v.co.x) > BW / 2 - 0.08 and v.co.z < 0.56:
        v.co.z -= 0.12
        v.co.x += math.copysign(0.02, v.co.x)
t = box("Battaniye", (BW + 0.02, 0.45, 0.03), (0, -0.78, 0.6), throw, G, 0.012, 1, 3)
soft(t, 0.008, 9.0)
for v in t.data.vertices:
    if abs(v.co.x) > BW / 2 - 0.06:
        v.co.z -= 0.2; v.co.x += math.copysign(0.025, v.co.x)
for x in (-0.38, 0.38):
    p = box("Yastik", (0.66, 0.42, 0.15), (x, BL / 2 - 0.32, 0.62), sheet, G, 0.06, 2, 2)
    soft(p, 0.01, 10.0)
    for v in p.data.vertices:   # yastık kenarları incelsin
        k = max(abs(v.co.x - x) / 0.33, abs(v.co.y - (BL / 2 - 0.32)) / 0.21)
        v.co.z = 0.62 + (v.co.z - 0.62) * (1.0 - 0.55 * k * k)
d2 = box("KirlentDekor", (0.42, 0.14, 0.38), (0.1, BL / 2 - 0.48, 0.72), throw, G, 0.05, 2, 1)
soft(d2, 0.008, 12.0)

# ---------------- Komodin (aynı modelden iki tane, Godot'ta kopyalanır)
G = "komodin"
box("Govde", (0.5, 0.4, 0.5), (0, 0, 0.3), walnut, G, 0.008)
box("Cekmece1", (0.46, 0.02, 0.19), (0, -0.205, 0.43), oak, G, 0.004)
box("Cekmece2", (0.46, 0.02, 0.19), (0, -0.205, 0.22), oak, G, 0.004)
for z in (0.43, 0.22):
    box("Kulp", (0.12, 0.02, 0.012), (0, -0.225, z + 0.05), brass, G, 0.004)
for sx in (-1, 1):
    for sy in (-1, 1):
        cyl("Ayak", 0.015, 0.012, 0.05, (sx * 0.21, sy * 0.16, 0.0), brass, G, 10)

# ---------------- Abajur (yükseklik 0,48)
G = "abajur"
cyl("Govde", 0.075, 0.06, 0.2, (0, 0, 0.0), ceramic, G, 28)
bm_o = groups[G][-1]
for v in bm_o.data.vertices:       # vazo karnı
    z = v.co.z / 0.2
    s = 1.0 + 0.35 * math.sin(z * math.pi)
    v.co.x *= s; v.co.y *= s
cyl("Boyun", 0.012, 0.012, 0.1, (0, 0, 0.2), brass, G, 10)
cyl("Sapka", 0.17, 0.11, 0.2, (0, 0, 0.27), shade, G, 32, caps=False)

# ---------------- Gardırop (120 x 60 x 210)
G = "gardirop"
box("Govde", (1.2, 0.6, 2.1), (0, 0, 1.08), white_lac, G, 0.008)
box("Baza", (1.16, 0.56, 0.05), (0, 0.01, 0.025), walnut, G, 0.004)
for x in (-0.3, 0.3):
    box("Kapak", (0.585, 0.02, 2.0), (x, -0.31, 1.08), white_lac, G, 0.006)
    box("Kulp", (0.016, 0.03, 0.4), (x + (0.26 if x < 0 else -0.26), -0.33, 1.1), brass, G, 0.006)

# ---------------- Perde (iki kanat, dalgalı)
G = "perde"
for sx in (-1, 1):
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=36, y_segments=6, size=0.5)
    for v in bm.verts:
        x = v.co.x; y = v.co.y
        v.co = Vector((x * 0.55, 0.0, (y + 0.5) * 2.35))
        v.co.y = 0.035 * math.sin(x * 34.0) * (0.6 + 0.4 * (1 - v.co.z / 2.35))
    bmesh.ops.translate(bm, vec=Vector((sx * 0.85, 0, 0.05)), verts=bm.verts)
    me = bpy.data.meshes.new("Perde"); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.materials.append(curtain); link("Perde", me, G)
    o = groups[G][-1]
    sol = o.modifiers.new("kalinlik", 'SOLIDIFY'); sol.thickness = 0.006
cyl("Korniş", 0.012, 0.012, 2.3, (0, 0, 0), brass, G, 10)
k = groups[G][-1]; k.rotation_euler.y = math.radians(90); k.location = (-1.15, 0.0, 2.43)
bpy.context.view_layer.update()

# ---------------- Pencere çerçevesi (1,4 x 1,4, iki kanat, iç boşluk camsız; cam Godot'ta)
G = "pencere"
FW, FH = 1.4, 1.4
for sx in (-1, 1):
    box("Dikey", (0.07, 0.12, FH), (sx * (FW / 2 - 0.035), 0, FH / 2), frame_m, G, 0.006)
for z in (0.035, FH - 0.035):
    box("Yatay", (FW, 0.12, 0.07), (0, 0, z), frame_m, G, 0.006)
box("Orta", (0.06, 0.1, FH), (0, 0, FH / 2), frame_m, G, 0.006)
box("Denizlik", (FW + 0.16, 0.24, 0.04), (0, -0.08, -0.02), white_lac, G, 0.006)

# ---------------- Halı (desenli, kenar püskülsüz basit)
G = "hali"
box("Hali", (1.7, 2.4, 0.012), (0, 0, 0.006), rug, G, 0.004)
box("Desen", (1.4, 2.1, 0.004), (0, 0, 0.013), rug2, G, 0.0)
box("Desen2", (1.2, 1.9, 0.004), (0, 0, 0.015), rug, G, 0.0)
box("Madalyon", (0.5, 0.7, 0.004), (0, 0, 0.017), rug2, G, 0.0)

# ---------------- Birleştir, dışa aktar (her grup ayrı düğüm)
tris = 0
for g, objs in groups.items():
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.convert(target='MESH')
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.join()
    ob = bpy.context.active_object; ob.name = g
    bpy.ops.object.shade_auto_smooth(angle=math.radians(40))
    n = sum(len(p.vertices) - 2 for p in ob.data.polygons); tris += n
    print("PARCA", g, n)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
print("OK toplam tris", tris)
