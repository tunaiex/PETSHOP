# Kullanıcının Yilbasi-Agaci_1.blend ağacını oyuna hazırlar.
# FULL = True (varsayılan, kullanıcı isteği "hafifletme"): iğneler, süsler, eğriler olduğu gibi kalır;
#   sadece LED'ler JSON'a alınır (oyunda yanıp sönsün diye), kamera/ışık/stüdyo silinir.
#   Uzaktan görünüşte Godot'nun içe aktarmada ürettiği LOD'lar devreye girer.
# FULL = False ise eski telefon bütçesi:
#  - 215 bin iğnenin (4 üçgen) %24'ü tek üçgen yaprağa çevrilir, biraz genişletilir
#  - süsler, dallar, kablo, kurdele: eğriler meshe çevrilip sadeleştirilir
#  - mikro LED'lerin yerleri ve renk grupları JSON'a yazılır, LED meshleri silinir:
#    oyunda MultiMesh ile tek tek yanıp söner (flicker)
#  - kamera, ışıklar, stüdyo zemini silinir; tüm parçalar tek objede birleşir (malzeme başına çizim)
# Çalıştırma: python3 -I tools/blender/yilbasi_agaci_oyun.py <Yilbasi.blend> <çıktı.glb> <ledler.json>
import bpy, bmesh, sys, json, math
import numpy as np
from mathutils import Vector
SRC, OUT, OUT_JSON = sys.argv[-3], sys.argv[-2], sys.argv[-1]
FULL = True
KEEP = 0.3
WIDEN = 1.7
bpy.ops.wm.open_mainfile(filepath=SRC)
sc = bpy.context.scene
for o in list(sc.objects):
    if o.type in ('CAMERA', 'LIGHT') or o.name.startswith("Stüdyo"):
        bpy.data.objects.remove(o, do_unlink=True)

def islands(me):
    nv = len(me.vertices)
    ev = np.zeros(len(me.edges) * 2, dtype=np.int64); me.edges.foreach_get("vertices", ev); ev = ev.reshape(-1, 2)
    lab = np.arange(nv)
    for _ in range(80):
        a = lab[ev[:, 0]]; b = lab[ev[:, 1]]; m = np.minimum(a, b)
        new = lab.copy(); np.minimum.at(new, ev[:, 0], m); np.minimum.at(new, ev[:, 1], m); new = new[new]
        if np.array_equal(new, lab):
            break
        lab = new
    return lab

# ---------------------------------------------------------------- LED'ler -> JSON
leds = []
for o in list(sc.objects):
    if o.type == 'MESH' and o.name.startswith("Mikro LED"):
        group = o.name.split("•")[-1].strip()
        me = o.data
        co = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
        lab = islands(me)
        mw = o.matrix_world
        for l in np.unique(lab):
            c = co[lab == l].mean(0)
            w = mw @ Vector(c)
            leds.append([round(w.x, 3), round(w.z, 3), round(-w.y, 3), group])   # Godot: x, y(yukarı), z
        bpy.data.objects.remove(o, do_unlink=True)
json.dump(leds, open(OUT_JSON, "w"))
print("LED", len(leds))

# ---------------------------------------------------------------- iğneler -> tek üçgen
if not FULL:
    nd = bpy.data.objects["Yoğun göknar iğneleri"]
    me = nd.data
    co = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    lab = islands(me)
    pmat = np.zeros(len(me.polygons), dtype=np.int64); me.polygons.foreach_get("material_index", pmat)
    ls = np.zeros(len(me.polygons), dtype=np.int64); me.polygons.foreach_get("loop_start", ls)
    lv = np.zeros(len(me.loops), dtype=np.int64); me.loops.foreach_get("vertex_index", lv)
    face_isl = lab[lv[ls]]
    isl_mat = {}
    for fi, il in zip(pmat, face_isl):
        isl_mat.setdefault(int(il), int(fi))
    order = np.argsort(lab)
    sl = lab[order]
    bounds = np.flatnonzero(np.diff(sl)) + 1
    groups = np.split(order, bounds)
    rng = np.random.default_rng(9)
    verts = []; faces = []; mats = []
    for g in groups:
        if rng.random() > KEEP or len(g) < 3:
            continue
        p = co[g]
        c = p.mean(0)
        d = np.linalg.norm(p - c, axis=1)
        tip = p[np.argmax(d)]
        base = p[np.argsort(d)[:-1]].mean(0) if len(p) > 3 else p[np.argmin(d)]
        axis = tip - base
        L = np.linalg.norm(axis) + 1e-9
        side = np.cross(axis / L, np.array([0.0, 0.0, 1.0]))
        if np.linalg.norm(side) < 1e-3:
            side = np.array([1.0, 0.0, 0.0])
        side /= np.linalg.norm(side)
        w = max(np.ptp(p, axis=0).min(), L * 0.05) * WIDEN * 0.5
        i = len(verts)
        verts += [tuple(base - side * w), tuple(base + side * w), tuple(tip + axis * 0.25)]
        faces.append((i, i + 1, i + 2))
        mats.append(isl_mat.get(int(lab[g[0]]), 0))
    nm = bpy.data.meshes.new("igneler")
    nm.from_pydata(verts, [], faces)
    for m in me.materials:
        nm.materials.append(m)
    nm.polygons.foreach_set("material_index", np.array(mats, dtype=np.int32))
    nm.update()
    no = bpy.data.objects.new("Igneler", nm); sc.collection.objects.link(no)
    no.matrix_world = nd.matrix_world.copy()
    bpy.data.objects.remove(nd, do_unlink=True)
    print("IGNE", len(faces))

# ---------------------------------------------------------------- eğriler -> mesh, sadeleştir
for o in list(sc.objects):
    if o.type == 'CURVE':
        if FULL:
            bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
            bpy.ops.object.convert(target='MESH')
            continue
        o.data.resolution_u = 4 if "dallar" in o.name else 6
        o.data.bevel_resolution = 1 if "dallar" in o.name or "askısı" in o.name else 2
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.convert(target='MESH')
for o in list(sc.objects):
    if o.type != 'MESH':
        continue
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    for mod in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
    n = len(o.data.polygons)
    ratio = 1.0
    if o.name.startswith("Asılı cam süs"):
        ratio = 0.35
    elif o.name.startswith("Süs başlığı"):
        ratio = 0.4
    elif "kablosu" in o.name or "dallar" in o.name:
        ratio = 0.5
    if ratio < 1.0 and n > 40 and not FULL:
        d = o.modifiers.new("d", "DECIMATE"); d.ratio = ratio
        bpy.ops.object.modifier_apply(modifier="d")

# ---------------------------------------------------------------- birleştir, dışa aktar
meshes = [o for o in sc.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.join()
tree = bpy.context.active_object; tree.name = "YilbasiAgaci"
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
tris = sum(len(p.vertices) - 2 for p in tree.data.polygons)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
print("OK tris", tris, "malzeme", len(tree.data.materials))
