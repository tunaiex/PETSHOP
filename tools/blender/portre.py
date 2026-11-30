# Hayvan profil fotoğrafı (PatiGram ve kartlar için, 480x480): yumuşak bej stüdyo, 3/4 önden.
# Model başı Blender -Y'ye bakmalı (tools/blender/kopekler2.py çıktıları).
# Çalıştırma: python3 -I tools/blender/portre.py <model.glb> <çıktı.png>
import bpy, sys, math
from mathutils import Vector
SRC, OUT = sys.argv[-2], sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
sc = bpy.context.scene
for o in list(sc.objects):
    if o.name.startswith("Icosphere"):
        bpy.data.objects.remove(o)
dg = bpy.context.evaluated_depsgraph_get()
pts = []
for o in sc.objects:
    if o.type == 'MESH':
        me = o.evaluated_get(dg).to_mesh()
        pts += [o.matrix_world @ v.co for v in me.vertices]
lo = Vector([min(p[k] for p in pts) for k in range(3)])
hi = Vector([max(p[k] for p in pts) for k in range(3)])
c = (lo + hi) / 2
r = (hi - lo).length * 0.5
# zemin
bpy.ops.mesh.primitive_plane_add(size=r * 40, location=(c.x, c.y, lo.z))
fl = bpy.context.active_object
fm = bpy.data.materials.new("zemin"); fm.use_nodes = True
fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.82, 0.78, 0.72, 1)
fm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
fl.data.materials.append(fm)
cam = bpy.data.cameras.new("c"); cam.lens = 70
co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
d = Vector((0.55, -1.0, 0.32)).normalized()
co.location = c + d * r * 4.6
co.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
for loc, en, sz in [((-1.2, -1.4, 1.6), 380, 3.0), ((1.6, -0.6, 1.0), 120, 2.0), ((0.0, 1.5, 1.8), 220, 2.0)]:
    L = bpy.data.lights.new("a", "AREA"); L.energy = en * r * r; L.size = sz * r
    lo2 = bpy.data.objects.new("a", L); sc.collection.objects.link(lo2)
    lo2.location = c + Vector(loc) * r * 2.2
    lo2.rotation_euler = (c - lo2.location).to_track_quat('-Z', 'Y').to_euler()
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.85, 0.82, 0.78, 1)
sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.35
sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.view_settings.view_transform = 'AgX'
sc.render.resolution_x = sc.render.resolution_y = 480
sc.render.filepath = OUT
bpy.ops.render.render(write_still=True)
