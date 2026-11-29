# Kedi yün yumağı (7 cm) ve köpek kauçuk topu (8 cm). Orijin topun merkezinde.
import bpy, bmesh, math, random, sys
from mathutils import Vector, Matrix, Euler
OUT = sys.argv[-1]
def mat(n, col, r, m=0.0):
    t = bpy.data.materials.new(n); t.use_nodes = True; b = t.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return t
def export(objs, path):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join()
    ob = bpy.context.active_object
    for p in ob.data.polygons: p.use_smooth = True
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
    print("OK", path.split('/')[-1], sum(len(p.vertices) - 2 for p in ob.data.polygons))
# Yün yumağı: çekirdek + rastgele açılarla sarılmış yün halkaları
bpy.ops.wm.read_factory_settings(use_empty=True); random.seed(4)
wool = mat("Yun", (0.75, 0.12, 0.2), 0.95); wool2 = mat("Yun2", (0.62, 0.08, 0.15), 0.95)
objs = []
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.031, segments=16, ring_count=10); c = bpy.context.active_object; c.data.materials.append(wool2); objs.append(c)
for i in range(16):
    bpy.ops.mesh.primitive_torus_add(major_radius=0.032, minor_radius=0.0035, major_segments=28, minor_segments=5,
        rotation=(random.uniform(0, math.pi), random.uniform(0, math.pi), random.uniform(0, math.pi)))
    t = bpy.context.active_object; t.data.materials.append(wool if i % 3 else wool2); objs.append(t)
# Sarkan bir uç
bpy.ops.mesh.primitive_cylinder_add(radius=0.003, depth=0.06, location=(0.03, 0.0, -0.022), rotation=(0, math.radians(70), math.radians(20)))
t = bpy.context.active_object; t.data.materials.append(wool); objs.append(t)
export(objs, OUT + "/yun_yumagi.glb")
# Kauçuk top: kırmızı, beyaz şeritli
bpy.ops.wm.read_factory_settings(use_empty=True)
red = mat("Kaucuk", (0.85, 0.12, 0.08), 0.45); white = mat("Serit", (0.95, 0.95, 0.92), 0.5)
objs = []
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.04, segments=24, ring_count=14); b = bpy.context.active_object; b.data.materials.append(red); objs.append(b)
for rot in [(0, 0, 0), (math.radians(90), 0, 0)]:
    bpy.ops.mesh.primitive_torus_add(major_radius=0.0395, minor_radius=0.003, major_segments=32, minor_segments=5, rotation=rot)
    t = bpy.context.active_object; t.data.materials.append(white); objs.append(t)
export(objs, OUT + "/kaucuk_top.glb")
