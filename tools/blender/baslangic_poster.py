import bpy, sys, math, random
from mathutils import Vector
out = sys.argv[-1]
P = "/home/user/PETSHOP/assets/models/"
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
random.seed(3)
def imp(p, loc, rz=0, s=1.0):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=p)
    new = set(bpy.data.objects) - before
    for o in new:
        if o.parent is None: o.location = loc; o.rotation_euler.z = math.radians(rz); o.scale = tuple(v * s for v in o.scale)
        if o.type == 'MESH' and o.name.startswith('Icosphere'): o.hide_render = True
    return new
def mat(n, col, r, **kw):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = r
    for k, v in kw.items(): b.inputs[k].default_value = v
    return m
def cube(size, loc, m):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc); o = bpy.context.active_object; o.scale = size; o.data.materials.append(m); return o
# Akvaryum duvarı: siyah çerçeveli, mavi ışıklı tanklar (4 sütun x 3 kat)
water = mat("Su", (0.3, 0.6, 0.95), 0.05, **{"Transmission Weight": 0.6, "IOR": 1.33, "Emission Color": (0.05, 0.3, 0.9, 1), "Emission Strength": 0.6})
glow = mat("Fon", (0.02, 0.2, 0.7), 0.6, **{"Emission Color": (0.05, 0.4, 1.0, 1), "Emission Strength": 4.0})
frame = mat("Cerceve", (0.02, 0.02, 0.025), 0.35)
sand = mat("Kum", (0.9, 0.86, 0.78), 0.9)
plant = mat("Bitki", (0.05, 0.45, 0.1), 0.5)
led = mat("Led", (1, 1, 1), 0.3, **{"Emission Color": (0.9, 0.95, 1.0, 1), "Emission Strength": 8.0})
fish = ["neon", "japon", "melek", "palyaco", "beta", "cerrah", "koi", "mandarin"]
fish = [f for f in fish if __import__("os").path.exists(P + "fish/%s.glb" % f)]
Y = 1.6
cube((5.4, 0.7, 0.5), (0, Y, 0.25), frame)
cube((5.4, 0.7, 0.14), (0, Y, 2.5), frame)
for col in range(4):
    x = -2.0 + col * 1.33
    for ly in (0.55, 1.2, 1.85):
        cube((1.2, 0.5, 0.5), (x, Y, ly + 0.25), water)
        cube((1.2, 0.02, 0.5), (x, Y + 0.26, ly + 0.25), glow)
        cube((1.2, 0.5, 0.05), (x, Y, ly + 0.025), sand)
        cube((1.24, 0.06, 0.12), (x, Y - 0.29, ly + 0.56), frame)
        cube((1.1, 0.03, 0.01), (x, Y - 0.25, ly + 0.5), led)
        for k in range(5):
            bpy.ops.mesh.primitive_cone_add(radius1=0.018, depth=0.16 + 0.1 * (k % 3), location=(x - 0.45 + k * 0.22, Y + 0.15, ly + 0.12))
            bpy.context.active_object.data.materials.append(plant)
        for k in range(3):
            imp(P + "fish/%s.glb" % random.choice(fish), (x + random.uniform(-0.4, 0.4), Y + random.uniform(-0.12, 0.08), ly + random.uniform(0.18, 0.38)), random.uniform(60, 120), 0.08)
    cube((0.06, 0.7, 2.4), (x + 0.665, Y, 1.4), frame)
cube((0.06, 0.7, 2.4), (-2.665, Y, 1.4), frame)
# Zemin: parlak terrazzo benzeri
floor = mat("Zemin", (0.16, 0.16, 0.17), 0.22)
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0)); bpy.context.active_object.data.materials.append(floor)
wall = mat("Duvar", (0.1, 0.11, 0.12), 0.8)
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 2.3, 5), rotation=(math.radians(90), 0, 0)); bpy.context.active_object.data.materials.append(wall)
# Hayvanlar
imp(P + "animals/kopek_alman_kurdu.glb", (-0.55, -0.4, 0), 205, 0.86)
imp(P + "animals/kedi_sfenks.glb", (0.75, -0.55, 0), 150, 0.56)
imp(P + "animals/kopek_shiba.glb", (0.2, 0.1, 0), 190, 0.77)
# Işık: sıcak anahtar, mavi kenar
w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
env = w.node_tree.nodes.new("ShaderNodeTexEnvironment"); env.image = bpy.data.images.load("/usr/local/lib/python3.13/site-packages/bpy/5.3/datafiles/studiolights/world/interior.exr")
w.node_tree.links.new(env.outputs[0], w.node_tree.nodes["Background"].inputs[0]); w.node_tree.nodes["Background"].inputs[1].default_value = 0.08
bpy.ops.object.light_add(type='AREA', location=(-2.5, -3.0, 2.6)); L = bpy.context.active_object; L.data.energy = 650; L.data.size = 2.0; L.data.color = (1.0, 0.86, 0.7)
L.rotation_euler = (Vector((0, 0, 0.5)) - L.location).to_track_quat('-Z', 'Y').to_euler()
bpy.ops.object.light_add(type='AREA', location=(0, 1.0, 1.2)); R = bpy.context.active_object; R.data.energy = 250; R.data.size = 3; R.data.color = (0.4, 0.65, 1.0)
R.rotation_euler = (Vector((0, -1, 0.4)) - R.location).to_track_quat('-Z', 'Y').to_euler()
bpy.ops.object.camera_add(location=(0.9, -4.2, 0.75)); cam = bpy.context.active_object; sc.camera = cam
cam.rotation_euler = (Vector((0.05, 0.4, 0.55)) - cam.location).to_track_quat('-Z', 'Y').to_euler(); cam.data.lens = 40
cam.data.dof.use_dof = True; cam.data.dof.focus_distance = 3.9; cam.data.dof.aperture_fstop = 2.8
sc.render.engine = 'CYCLES'; sc.cycles.samples = 80; sc.cycles.use_denoising = True; sc.view_settings.view_transform = 'AgX'
sc.view_settings.look = 'AgX - Medium High Contrast'
sc.render.resolution_x = 1920; sc.render.resolution_y = 1080; sc.render.filepath = out
bpy.ops.render.render(write_still=True)
