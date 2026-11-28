# Rocketbox avatarını Godot için GLB'ye çevirir: Mixamo kemik adları, 1024 dokular, ölçek/yön uygulanmış.
# Kullanım: python3 rocketbox_cevir.py -- <avatar.fbx> <Textures klasörü> <çıktı.glb>
# Kaynak: https://github.com/microsoft/Microsoft-Rocketbox (MIT). Dokular PIL ile 1024 JPEG/PNG olarak yazılır (Godot Blender JPEG’ini okuyamıyor).
import bpy, sys, os, glob, math
fbx, texdir, out = sys.argv[-3:]
name = os.path.splitext(os.path.basename(out))[0]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=fbx)
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
for o in [o for o in bpy.data.objects if o.type not in ('MESH', 'ARMATURE')]:
    bpy.data.objects.remove(o)
MAP = {"Pelvis": "Hips", "Spine": "Spine", "Spine1": "Spine1", "Spine2": "Spine2", "Neck": "Neck", "Head": "Head",
       "L Clavicle": "LeftShoulder", "L UpperArm": "LeftArm", "L Forearm": "LeftForeArm", "L Hand": "LeftHand",
       "R Clavicle": "RightShoulder", "R UpperArm": "RightArm", "R Forearm": "RightForeArm", "R Hand": "RightHand",
       "L Thigh": "LeftUpLeg", "L Calf": "LeftLeg", "L Foot": "LeftFoot", "L Toe0": "LeftToeBase",
       "R Thigh": "RightUpLeg", "R Calf": "RightLeg", "R Foot": "RightFoot", "R Toe0": "RightToeBase"}
for b in arm.data.bones:
    k = b.name[6:] if b.name.startswith("Bip01 ") else b.name
    new = "rb_" + MAP.get(k, k.replace(" ", ""))
    if b.name == "Bip01": new = "rb_Root"
    old = b.name
    b.name = new
    for m in meshes:
        vg = m.vertex_groups.get(old)
        if vg: vg.name = new
for o in bpy.data.objects: o.animation_data_clear()
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
# Ölçek ve dönüşü uygula (Max'ten 0.01 ölçek, -90° Z)
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = arm
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
# Yüzü -Y'ye (glTF +Z) baksın: burun/ayak ucu yönünü kontrol et
pb = arm.data.bones
head = arm.matrix_world @ pb["rb_Head"].head_local
toe = arm.matrix_world @ pb["rb_LeftToeBase"].head_local
foot = arm.matrix_world @ pb["rb_LeftFoot"].head_local
d = toe - foot
ang = math.atan2(d.x, -d.y)  # -Y ise 0
if abs(ang) > 0.3:
    arm.rotation_euler.z = -ang
    bpy.ops.object.transform_apply(rotation=True)
print("FACE", round(math.degrees(ang)), "height", round(head.z, 3))
# Tabanı z=0'a oturt
zmin = min((m.matrix_world @ v.co).z for m in meshes for v in m.data.vertices)
for o in [arm]: o.location.z -= zmin
bpy.ops.object.transform_apply(location=True)
# Malzemeler: dokuları küçült, PBR kur
tmp = os.path.join(os.path.dirname(out), "_tex_" + name); os.makedirs(tmp, exist_ok=True)
from PIL import Image as PImage
def img(path, size, fmt, data=False):
    ext = ".jpg" if fmt == "JPEG" else ".png"
    p = os.path.join(tmp, os.path.basename(path)[:-4] + ext)
    im = PImage.open(path); im = im.convert("RGBA" if fmt == "PNG" else "RGB").resize((size, size), PImage.LANCZOS)
    im.save(p, quality=85) if fmt == "JPEG" else im.save(p, optimize=True)
    j = bpy.data.images.load(p)
    if data: j.colorspace_settings.name = "Non-Color"
    return j
tex = {os.path.basename(p)[5:-4]: p for p in glob.glob(texdir + "/*.tga")}  # body_color, head_normal...
for m in meshes:
    for slot in m.material_slots:
        mt = slot.material; part = mt.name.split("_")[-1]  # body / head / opacity
        mt.use_nodes = True; nt = mt.node_tree; nt.nodes.clear()
        o = nt.nodes.new("ShaderNodeOutputMaterial"); b = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(b.outputs[0], o.inputs[0])
        b.inputs["Roughness"].default_value = 0.6 if part == "body" else 0.5
        if f"{part}_color" in tex:
            t = nt.nodes.new("ShaderNodeTexImage"); t.image = img(tex[f"{part}_color"], 1024, "PNG" if part == "opacity" else "JPEG")
            nt.links.new(t.outputs[0], b.inputs["Base Color"])
            if part == "opacity":
                nt.links.new(t.outputs[1], b.inputs["Alpha"]); mt.surface_render_method = 'DITHERED'
        if f"{part}_normal" in tex:
            t = nt.nodes.new("ShaderNodeTexImage"); t.image = img(tex[f"{part}_normal"], 1024, "JPEG", True)
            n = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(t.outputs[0], n.inputs[1]); nt.links.new(n.outputs[0], b.inputs["Normal"])
from mathutils import Matrix
for pb in arm.pose.bones: pb.matrix_basis = Matrix.Identity(4)
arm.name = "Iskelet"; arm.data.name = "Iskelet"
tris = sum(len(p.vertices) - 2 for m in meshes for p in m.data.polygons)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True, export_animations=False,
                          export_skins=True, export_image_format='AUTO', export_jpeg_quality=85)
print("OK", name, "tris", tris, "kb", os.path.getsize(out) // 1024)
