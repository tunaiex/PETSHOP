import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix
OUT = sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
def mat(n, col, r, m=0.0):
    t = bpy.data.materials.new(n); t.use_nodes = True; b = t.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return t
M_WIRE = mat("SiyahTel", (0.015, 0.015, 0.016), 0.42)
M_STEEL = mat("Celik", (0.75, 0.76, 0.78), 0.3, 1.0)
M_FAB = mat("Kumas", (0.55, 0.47, 0.38), 0.9)
M_FAB2 = mat("KumasIc", (0.82, 0.78, 0.72), 0.95)
M_WOOD = mat("Ahsap", (0.42, 0.27, 0.14), 0.6)
grass = mat("SuniCim", (1, 1, 1), 0.85)
tn = grass.node_tree.nodes.new("ShaderNodeTexImage"); tn.image = bpy.data.images.load(os.path.join(os.path.dirname(OUT), "cim.jpg"))
grass.node_tree.links.new(tn.outputs[0], grass.node_tree.nodes["Principled BSDF"].inputs["Base Color"])

def tube(bm, a, b, r, seg=6):
    a, b = Vector(a), Vector(b); d = b - a; L = d.length
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=L)
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4(), verts=res["verts"])
def sphere(bm, c, r):
    res = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=r)
    bmesh.ops.translate(bm, vec=Vector(c), verts=res["verts"])
def obj(name, bm, m):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.materials.append(m); o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); return o

# --- Sekizgen oyun parkı: 8 panel, 0,9 m yüksek, panel 0,95 m (çap ~2,5 m)
N, PW, H = 8, 0.95, 0.9
R = PW / (2 * math.sin(math.pi / N))
ang0 = -math.pi / N  # 0. panel (kapı) tam önde (-Y) dursun
V = [Vector((R * math.sin(ang0 + i * 2 * math.pi / N), -R * math.cos(ang0 + i * 2 * math.pi / N), 0)) for i in range(N)]
wire = bmesh.new(); steel = bmesh.new()
for i in range(N):
    a, b = V[i], V[(i + 1) % N]
    tube(wire, a + Vector((0, 0, 0.02)), a + Vector((0, 0, H + 0.04)), 0.014, 8)  # dikme
    sphere(wire, a + Vector((0, 0, H + 0.05)), 0.022)                              # top başlık
    sphere(wire, a + Vector((0, 0, 0.012)), 0.02)                                  # ayak
    inset = (b - a).normalized() * 0.03
    pa, pb = a + inset, b - inset
    for z in (0.06, H * 0.5, H):
        tube(wire, pa + Vector((0, 0, z)), pb + Vector((0, 0, z)), 0.009 if z != H * 0.5 else 0.005, 6)
    door = (i == 0)
    n = 13
    for k in range(1, n):
        p = pa.lerp(pb, k / n)
        if door and 3 <= k <= 9:
            continue
        tube(wire, p + Vector((0, 0, 0.06)), p + Vector((0, 0, H)), 0.0035, 5)
    if door:
        # Kapı: iç çerçeve + teller + sürgü
        da, db = pa.lerp(pb, 2.6 / n), pa.lerp(pb, 9.4 / n)
        for z in (0.1, H - 0.05):
            tube(wire, da + Vector((0, 0, z)), db + Vector((0, 0, z)), 0.007, 6)
        for p in (da, db):
            tube(wire, p + Vector((0, 0, 0.1)), p + Vector((0, 0, H - 0.05)), 0.007, 6)
        for k in range(1, 8):
            p = da.lerp(db, k / 8)
            tube(wire, p + Vector((0, 0, 0.1)), p + Vector((0, 0, H - 0.05)), 0.0035, 5)
        sl = db + (b - a).normalized() * 0.02
        tube(steel, sl + Vector((-0.05 * (b - a).normalized().x, -0.05 * (b - a).normalized().y, H * 0.62)), sl + Vector((0.03 * (b - a).normalized().x, 0.03 * (b - a).normalized().y, H * 0.62)), 0.006, 8)
        for t in (0.25, 0.75):  # menteşeler
            tube(steel, da + Vector((0, 0, H * t - 0.025)), da + Vector((0, 0, H * t + 0.025)), 0.011, 8)
o_wire = obj("ParkTel", wire, M_WIRE); o_steel = obj("ParkCelik", steel, M_STEEL)
# Suni çim zemin (sekizgen, ince)
g = bmesh.new()
r_in = R * math.cos(math.pi / N) - 0.03
verts_top = [g.verts.new(Vector((v.x, v.y, 0)) * (r_in / (R * math.cos(math.pi / N))) + Vector((0, 0, 0.012))) for v in V]
g.faces.new(verts_top)
bmesh.ops.extrude_face_region(g, geom=list(g.faces))
for v in g.verts:
    if v not in verts_top: pass
g.verts.ensure_lookup_table()
for v in g.verts[N:]: v.co.z = 0.001
bmesh.ops.recalc_face_normals(g, faces=g.faces)
uv = g.loops.layers.uv.new()
for f in g.faces:
    for l in f.loops: l[uv].uv = (l.vert.co.x * 1.2, l.vert.co.y * 1.2)
o_g = obj("SuniCim", g, grass)
for p in o_g.data.polygons: p.use_smooth = False
# Tabela tahtası (yazıyı oyun koyar): ön panelin üstünde, iki zincirle asılı
board = bmesh.new()
mid = (V[0] + V[1]) / 2; out = Vector((mid.x, mid.y, 0)).normalized()
res = bmesh.ops.create_cube(board, size=1.0); bmesh.ops.scale(board, vec=(0.62, 0.025, 0.2), verts=res["verts"])
bmesh.ops.bevel(board, geom=list(board.edges), offset=0.006, segments=2, affect='EDGES')
bmesh.ops.translate(board, vec=mid + out * 0.03 + Vector((0, 0, H + 0.16)), verts=board.verts)
o_b = obj("Tabela", board, M_WOOD)
ch = bmesh.new()
for s in (-0.25, 0.25):
    p = mid + out * 0.03 + Vector((s, 0, 0))
    tube(ch, p + Vector((0, 0, H)), p + Vector((0, 0, H + 0.26)), 0.003, 4)
o_c = obj("Zincir", ch, M_STEEL)
bpy.ops.object.select_all(action='DESELECT')
for o in (o_wire, o_steel, o_g, o_b, o_c): o.select_set(True)
bpy.context.view_layer.objects.active = o_wire
bpy.ops.object.join(); park = bpy.context.active_object; park.name = "OyunParki"
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
print("PARK tris", sum(len(p.vertices) - 2 for p in park.data.polygons), "R", round(R, 3), "tabela", [round(x, 3) for x in (mid + out * 0.03 + Vector((0, 0, H + 0.16)))])
park.hide_set(True); park.select_set(False)

# --- Yuvarlak minder: kenarı kabarık simit + iç yastık
bm = bmesh.new()
res = bmesh.ops.create_circle(bm, cap_ends=False, segments=32, radius=0.33)
# simit: create torus manually
bm.free(); bm = bmesh.new()
RM, rm = 0.3, 0.085
rings, segs = 32, 12
grid = []
for i in range(rings):
    th = 2 * math.pi * i / rings; row = []
    for j in range(segs):
        ph = 2 * math.pi * j / segs
        rr = rm * (1.0 + 0.06 * math.sin(th * 6))  # dikiş dalgası
        row.append(bm.verts.new(((RM + rr * math.cos(ph)) * math.cos(th), (RM + rr * math.cos(ph)) * math.sin(th), rm * 0.9 + rr * 0.9 * math.sin(ph))))
    grid.append(row)
for i in range(rings):
    for j in range(segs):
        bm.faces.new((grid[i][j], grid[(i + 1) % rings][j], grid[(i + 1) % rings][(j + 1) % segs], grid[i][(j + 1) % segs]))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
o_t = obj("MinderKenar", bm, M_FAB)
bm = bmesh.new()
res = bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=8, radius=0.27)
bmesh.ops.scale(bm, vec=(1, 1, 0.18), verts=res["verts"]); bmesh.ops.translate(bm, vec=(0, 0, 0.05), verts=res["verts"])
o_i = obj("MinderIc", bm, M_FAB2)
bpy.ops.object.select_all(action='DESELECT'); o_t.select_set(True); o_i.select_set(True)
bpy.context.view_layer.objects.active = o_t; bpy.ops.object.join(); md = bpy.context.active_object; md.name = "Minder"
md.modifiers.new("ss", "SUBSURF").levels = 1
bpy.ops.export_scene.gltf(filepath=OUT.replace("oyun_parki", "pet_minder"), export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
print("MINDER ok")
