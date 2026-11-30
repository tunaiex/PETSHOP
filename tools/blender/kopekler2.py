# Kullanıcının "Köpekler2" paketi: chihuahua (kostümlü), doberman, bulldog yavrusu, corgi, tavşan.
# Geometri ve doku olduğu gibi kalır (hafifletme yok). Yapılanlar:
#  - kopuk doku yolları paketteki dosyalara bağlanır, dokular GLB'ye gömülür
#  - kafa yönü bulunur (en yüksek noktalar), model kafası Blender -Y (glTF +Z) olacak şekilde
#    bir kök boşluğa bağlanıp döndürülür; ayak tabanı z=0, merkez orijinde
#  - aynı dosyada birden fazla kopya varsa ilk kopya alınır
# Çalıştırma: python3 -I tools/blender/kopekler2.py <tür> <girdi> <çıktı.glb> [doku...]
import bpy, sys, os, math
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
KIND, SRC, OUT = args[0], args[1], args[2]
TEX = args[3:]
ext = os.path.splitext(SRC)[1].lower()
if ext == ".blend":
    bpy.ops.wm.open_mainfile(filepath=SRC)
    for o in list(bpy.context.scene.objects):
        if o.type in ('CAMERA', 'LIGHT'):
            bpy.data.objects.remove(o)
else:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=SRC)
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=SRC)
    elif ext == ".obj":
        bpy.ops.wm.obj_import(filepath=SRC)
sc = bpy.context.scene
if bpy.context.view_layer.objects.active and bpy.context.view_layer.objects.active.mode != 'OBJECT':
    bpy.ops.object.mode_set(mode='OBJECT')

# Doberman: üç kopyadan ilki (Plane + metarig)
if KIND == "doberman":
    for n in ["Plane.004", "Plane.005", "metarig.001", "metarig.002"]:
        if n in bpy.data.objects:
            bpy.data.objects.remove(bpy.data.objects[n])

def load_img(path):
    im = bpy.data.images.load(path)
    im.pack()
    return im

# Doku bağlama
if TEX:
    base = load_img(TEX[0])
    normal = load_img(TEX[1]) if len(TEX) > 1 else None
    if normal:
        normal.colorspace_settings.name = 'Non-Color'
    for o in sc.objects:
        if o.type != 'MESH':
            continue
        if not o.data.materials or o.data.materials[0] is None:
            o.data.materials.clear()
            o.data.materials.append(bpy.data.materials.new(KIND))
        for m in o.data.materials:
            if m is None:
                continue
            m.use_nodes = True
            nt = m.node_tree
            bsdf = [n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED']
            if not bsdf:
                continue
            bsdf = bsdf[0]
            tex = [n for n in nt.nodes if n.type == 'TEX_IMAGE']
            t = tex[0] if tex else nt.nodes.new("ShaderNodeTexImage")
            t.image = base
            nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
            if normal:
                tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = normal
                nm = nt.nodes.new("ShaderNodeNormalMap")
                nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
                nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
            # Dokunun alfa kanalı boyama artığı: opak olsun (yoksa model yarı saydam/gri görünür)
            for l in list(nt.links):
                if l.to_node == bsdf and l.to_socket.name == "Alpha":
                    nt.links.remove(l)
            bsdf.inputs["Alpha"].default_value = 1.0
            base.alpha_mode = 'NONE'
            bsdf.inputs["Roughness"].default_value = 0.75
            if "Specular IOR Level" in bsdf.inputs:
                bsdf.inputs["Specular IOR Level"].default_value = 0.3

# Kafa yönü: en yüksek %8 noktaların yatay ortalaması, gövde merkezine göre
dg = bpy.context.evaluated_depsgraph_get()
pts = []
for o in sc.objects:
    if o.type == 'MESH' and o.visible_get():
        me = o.evaluated_get(dg).to_mesh()
        mw = o.matrix_world
        pts += [mw @ v.co for v in me.vertices]
        o.evaluated_get(dg).to_mesh_clear()
lo = Vector([min(p[k] for p in pts) for k in range(3)])
hi = Vector([max(p[k] for p in pts) for k in range(3)])
ctr = (lo + hi) / 2
zs = sorted(p.z for p in pts)
zcut = zs[int(len(zs) * 0.92)]
top = [p for p in pts if p.z >= zcut]
hc = sum(top, Vector()) / len(top)
d = Vector((hc.x - ctr.x, hc.y - ctr.y, 0))
# uzun eksen boyunca yön (yan yöndeki küçük sapmaları yok say)
if (hi.x - lo.x) > (hi.y - lo.y):
    d = Vector((math.copysign(1, d.x), 0, 0))
else:
    d = Vector((0, math.copysign(1, d.y), 0))
yaw = math.atan2(d.y, d.x)
want = math.atan2(-1, 0)            # Blender -Y
rot = want - yaw
from mathutils import Matrix
R = Matrix.Rotation(rot, 4, 'Z')
rc = R @ Vector((ctr.x, ctr.y, lo.z))
M = Matrix.Translation(-rc) @ R
for o in list(sc.objects):
    if o.parent is None:
        o.matrix_world = M @ o.matrix_world
bpy.context.view_layer.update()
# Dönüşü ve ölçeği veriye işle (iskelet + deri birlikte): kök düğüm dönüşsüz kalır
for o in sc.objects:
    o.hide_set(False)
    o.select_set(o.type in ('MESH', 'ARMATURE', 'EMPTY'))
bpy.context.view_layer.objects.active = next((o for o in sc.objects if o.type == 'ARMATURE'), next(o for o in sc.objects if o.type == 'MESH'))
try:
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
except RuntimeError as e:
    print("uygulanamadı", e)
print("YÖN", KIND, "kafa", tuple(round(x, 2) for x in d), "döndürme", round(math.degrees(rot)), "boy", tuple(round(x, 2) for x in (hi - lo)))
for o in sc.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True,
                          export_animations=True, export_skins=True, export_image_format='AUTO')
print("OK", OUT)
