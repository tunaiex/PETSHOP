# Kullanıcının "Simple Storefront Interiors" paketi: tek objedeki iç mekân kutularını ayrı
# parçalara böler, her birinin orijinini ön-alt-orta noktasına alır (açık yüz glTF +Z = Blender -Y),
# pişmiş renk ve ışık dokularıyla tek GLB'de dışa aktarır (her parça ayrı düğüm: ic_00..).
# Geometri ve doku olduğu gibi kalır.
# Çalıştırma: python3 -I tools/blender/dukkan_icleri.py <SIMPLE INTERIORS.blend> <çıktı.glb> <bilgi.json>
import bpy, bmesh, sys, json
from mathutils import Vector
SRC, OUT, OUT_JSON = sys.argv[-3], sys.argv[-2], sys.argv[-1]
bpy.ops.wm.open_mainfile(filepath=SRC)
sc = bpy.context.scene
for o in list(sc.objects):
    if o.name != "Cube":
        bpy.data.objects.remove(o, do_unlink=True)
o = bpy.data.objects["Cube"]
bpy.context.view_layer.objects.active = o; o.select_set(True)
for m in list(o.modifiers):
    try:
        bpy.ops.object.modifier_apply(modifier=m.name)
    except RuntimeError:
        o.modifiers.remove(m)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.separate(type='LOOSE')
bpy.ops.object.mode_set(mode='OBJECT')
parts = [p for p in sc.objects if p.type == 'MESH']
parts.sort(key=lambda p: (round(-max((p.matrix_world @ Vector(c)).z for c in p.bound_box), 0), min((p.matrix_world @ Vector(c)).x for c in p.bound_box)))
info = []
for i, p in enumerate(parts):
    bb = [p.matrix_world @ Vector(c) for c in p.bound_box]
    lo = Vector([min(v[k] for v in bb) for k in range(3)]); hi = Vector([max(v[k] for v in bb) for k in range(3)])
    front = Vector(((lo.x + hi.x) / 2, lo.y, lo.z))     # açık ön yüz -Y, taban
    for v in p.data.vertices:
        v.co -= front
    p.location = (0, 0, 0)
    p.name = "ic_%02d" % i
    size = hi - lo
    info.append({"id": p.name, "w": round(size.x, 3), "h": round(size.z, 3), "d": round(size.y, 3)})
mat = parts[0].data.materials[0]
nt = mat.node_tree
bsdf = [n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'][0]
imgs = [n for n in nt.nodes if n.type == 'TEX_IMAGE']
for n in imgs:
    if n.image and "Diffuse" in n.image.name:
        nt.links.new(n.outputs["Color"], bsdf.inputs["Base Color"])
    elif n.image:
        nt.links.new(n.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.0
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
json.dump(info, open(OUT_JSON, "w"), indent=1)
print("OK", len(parts), "parça")
