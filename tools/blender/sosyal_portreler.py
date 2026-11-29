# PatiGram (oyun içi sosyal medya) için hayvan fotoğrafları: her hayvan modeli yumuşak ışıklı bir stüdyoda.
# Çalıştırma: python3 -I tools/blender/sosyal_portreler.py <çıktı_klasörü>   (PNG yazar; JPEG'e PIL ile çevrilir)
import bpy, sys, math, os
import numpy as np
from mathutils import Vector
OUT = sys.argv[-1]
ONLY = sys.argv[-2] if len(sys.argv) > 2 and not sys.argv[-2].endswith(".py") else ""
A = "/home/user/PETSHOP/assets/models/animals/"
SHOTS = [  # dosya, renk (arka plan), kamera açısı (derece), yükseklik çarpanı
    ("kopek_alman_kurdu", (0.85, 0.78, 0.65), 35, 0.55),
    ("kopek_shiba", (0.95, 0.82, 0.7), -30, 0.5),
    ("labrador", (0.7, 0.82, 0.9), 40, 0.6),
    ("kedi_munchkin", (0.9, 0.75, 0.8), -35, 0.55),
    ("kedi_sfenks", (0.75, 0.85, 0.75), 30, 0.55),
    ("kopek_melez", (0.88, 0.85, 0.72), -40, 0.55),
    ("cennet_papagani", (0.72, 0.88, 0.86), 30, 0.5),
    ("hamster", (0.95, 0.88, 0.7), -30, 0.5),
]
for name, bg, ang, hk in SHOTS:
    if ONLY and name != ONLY:
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=A + name + ".glb")
    meshes = [o for o in sc.objects if o.type == 'MESH']
    deps = bpy.context.evaluated_depsgraph_get()
    lo = Vector((1e9, 1e9, 1e9)); hi = -lo
    for o in meshes:
        ev = o.evaluated_get(deps); me = ev.to_mesh()
        for v in me.vertices:
            p = o.matrix_world @ v.co
            lo = Vector(map(min, lo, p)); hi = Vector(map(max, hi, p))
        ev.to_mesh_clear()
    size = max((hi - lo).length, 0.001)
    c = (lo + hi) / 2
    # Zemin ve arka plan (sonsuz fon)
    bpy.ops.mesh.primitive_plane_add(size=size * 30, location=(c.x, c.y, lo.z))
    fl = bpy.context.active_object
    m = bpy.data.materials.new("fon"); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*bg, 1); b.inputs["Roughness"].default_value = 0.8
    fl.data.materials.append(m)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*bg, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.45
    for loc, e in [((2, -2, 3), 380), ((-3, -1, 2), 140), ((0, 3, 3), 180)]:
        L = bpy.data.lights.new("l", "AREA"); L.energy = e * size * size; L.size = size * 2
        lo_ = bpy.data.objects.new("l", L); sc.collection.objects.link(lo_)
        lo_.location = c + Vector(loc) * size
        lo_.rotation_euler = (c - lo_.location).to_track_quat('-Z', 'Y').to_euler()
    cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
    cam.lens = 70
    a = math.radians(ang)
    # glTF +Z (ön) -> Blender -Y: kamerayı hayvanın önüne, biraz yana koy
    d = size * 1.9
    co.location = c + Vector((math.sin(a) * d, -math.cos(a) * d, size * hk))
    co.rotation_euler = (c + Vector((0, 0, size * 0.05)) - co.location).to_track_quat('-Z', 'Y').to_euler()
    cam.dof.use_dof = name != "hamster"; cam.dof.focus_distance = d; cam.dof.aperture_fstop = 2.8
    sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x = 480; sc.render.resolution_y = 480
    sc.view_settings.view_transform = 'AgX'
    # 1. geçiş: saydam fonla hayvanın kadrajdaki yerini bul, kamerayı yaklaştır ve ortala
    fl.hide_render = True
    sc.render.film_transparent = True
    for it in range(2):
        tmp = os.path.join(OUT, "_tmp.png")
        sc.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(tmp)
        px = np.array(img.pixels[:]).reshape(480, 480, 4)
        bpy.data.images.remove(img)
        ys, xs = np.nonzero(px[:, :, 3] > 0.3)
        if len(xs) == 0:
            break
        fx = (xs.max() - xs.min()) / 480.0; fy = (ys.max() - ys.min()) / 480.0
        frac = max(fx, fy)
        cx = (xs.max() + xs.min()) / 2 / 480.0 - 0.5; cy = (ys.max() + ys.min()) / 2 / 480.0 - 0.5
        cam.shift_x += cx; cam.shift_y += cy
        cam.lens *= 0.62 / max(frac, 0.05)
        cam.shift_x *= 0.62 / max(frac, 0.05) if False else 1.0
    os.remove(tmp)
    fl.hide_render = False
    sc.render.film_transparent = False
    sc.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("OK", name)
