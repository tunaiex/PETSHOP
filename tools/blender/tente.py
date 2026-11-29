# Gerçekçi mafsallı kol tente (2,4 m): kumaş hafif sarkar, önde dalgalı saçak, alüminyum ön
# profil, iki katlanır kol ve duvar bağlantısı. Kumaş: koyu yeşil / krem çizgi, dokuma dokusu.
# Godot uzayında kurulur: orijin duvar üst orta noktası, tente +Z (Blender -Y) yönüne açılır.
# Çalıştırma: python3 -I tools/blender/tente.py <çıktı.glb> <doku_klasörü>
import bpy, bmesh, math, sys, os
import numpy as np
from PIL import Image
OUT, TEXDIR = sys.argv[-2], sys.argv[-1]
W, DEPTH, DROP, VAL = 2.4, 1.05, 0.34, 0.2

# Kumaş dokusu: çizgiler (12 cm) + dokuma gürültüsü + saçak alt kenarı için alfa (dalgalı kesim)
N = 1024
u = np.linspace(0, 1, N)[None, :].repeat(N, 0)
v = np.linspace(0, 1, N)[:, None].repeat(N, 1)
stripe = (np.floor(u * W / 0.12) % 2).astype(float)
green = np.array([0.1, 0.3, 0.22]); cream = np.array([0.93, 0.9, 0.8])
col = green * (1 - stripe[..., None]) + cream * stripe[..., None]
weave = 0.94 + 0.06 * (np.sin(u * N * 1.6) * np.sin(v * N * 1.6))
rng = np.random.default_rng(2)
col *= (weave * (0.97 + 0.03 * rng.random((N, N))))[..., None]
# Üst %18'lik bant saçak: v 0.82..1 -> dalgalı alt kenar (alfa)
alpha = np.ones((N, N))
val = v > 0.82
scal = 0.82 + 0.18 * (0.55 + 0.45 * np.abs(np.cos(u * W / 0.24 * math.pi)))
alpha[val & (v > scal)] = 0.0
trim = (v > 0.815) & (v < 0.83)
col[trim] = np.array([0.82, 0.68, 0.38])
img = np.dstack([np.clip(col, 0, 1), alpha])
tex = os.path.join(TEXDIR, "tente_kumas.png")
Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(tex)

bpy.ops.wm.read_factory_settings(use_empty=True)
objs = []

def link(name, bm, m):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.materials.append(m); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); objs.append(o); return o

def mat(n, col, r, m=0.0, tex=None):
    t = bpy.data.materials.new(n); t.use_nodes = True; b = t.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if tex:
        tn = t.node_tree.nodes.new("ShaderNodeTexImage"); tn.image = bpy.data.images.load(tex)
        t.node_tree.links.new(tn.outputs["Color"], b.inputs["Base Color"])
        t.node_tree.links.new(tn.outputs["Alpha"], b.inputs["Alpha"])
        t.surface_render_method = 'DITHERED'
    return t

fabric = mat("TenteKumas", (1, 1, 1), 0.85, tex=tex)
alu = mat("Aluminyum", (0.75, 0.76, 0.78), 0.32, 1.0)
dark = mat("KolSiyah", (0.1, 0.1, 0.11), 0.45, 0.6)

# Blender: x = genişlik, -y = dışarı (Godot +Z), z = yukarı
NX, NY = 24, 10
bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UV")
grid = []
for j in range(NY + 1):
    t = j / NY
    row = []
    for i in range(NX + 1):
        s = i / NX
        x = (s - 0.5) * W
        y = -t * DEPTH
        sag = 0.035 * math.sin(math.pi * t) * (0.7 + 0.3 * math.cos((s - 0.5) * math.pi * 2 * 5) ** 2)
        z = -t * DROP - sag
        row.append(bm.verts.new((x, y, z)))
    grid.append(row)
for j in range(NY):
    for i in range(NX):
        f = bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
        for lp, (ii, jj) in zip(f.loops, [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]):
            lp[uvl].uv = (ii / NX, jj / NY * 0.8)
# Saçak: ön kenardan aşağı sarkan şerit (dokunun üst %18'i, dalgalı alfa kesim)
val = []
for k in range(3):
    t = k / 2
    val.append([bm.verts.new(((i / NX - 0.5) * W, -DEPTH - 0.005, -DROP - t * VAL)) for i in range(NX + 1)])
for k in range(2):
    for i in range(NX):
        f = bm.faces.new((val[k][i], val[k][i + 1], val[k + 1][i + 1], val[k + 1][i]))
        for lp, (ii, kk) in zip(f.loops, [(i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1)]):
            lp[uvl].uv = (ii / NX, 0.82 + 0.18 * kk / 2)
link("Kumas", bm, fabric)

def tube(name, a, b, r, m, seg=10):
    from mathutils import Vector, Matrix
    a, b = Vector(a), Vector(b); bm = bmesh.new()
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=(b - a).length)
    q = Vector((0, 0, 1)).rotation_difference((b - a).normalized())
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4(), verts=res["verts"])
    return link(name, bm, m)

def box(name, size, loc, m):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(size) * 0.3, segments=1, affect='EDGES')
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    return link(name, bm, m)

# Ön profil (alüminyum) ve duvar rulo kasası
box("OnProfil", (W, 0.06, 0.07), (0, -DEPTH, -DROP + 0.01), alu)
box("Kasa", (W + 0.04, 0.14, 0.13), (0, -0.03, 0.03), alu)
# Katlanır kollar: duvardan öne, dirsekli
for sx in (-1, 1):
    x = sx * (W * 0.5 - 0.15)
    wall = (x, -0.04, -0.55)
    elbow = (x - sx * 0.25, -0.62, -0.42)
    front = (x, -DEPTH + 0.02, -DROP - 0.01)
    tube("Kol1", wall, elbow, 0.018, dark)
    tube("Kol2", elbow, front, 0.016, dark)
    box("KolBaglanti", (0.08, 0.05, 0.12), (x, -0.02, -0.55), dark)

bpy.ops.object.select_all(action='DESELECT')
for o in objs: o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
print("OK tente", sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons))
