# Dört ayaklı otomatik iskelet + animasyon (Köpekler2 paketi için).
# Girdi: tools/blender/kopekler2.py çıktısı (baş -Y'de, taban z=0). Varsa eski iskelet
# modelin dinlenme pozuna uygulanıp silinir; geometri ve dokular olduğu gibi kalır.
#  - iskelet: kök, kalça, sırt, göğüs, boyun, kafa, kuyruk (2), 4 bacak x (üst, alt, pati)
#    yerleri modelin kendi şeklinden bulunur (bacak kümeleri, karın/sırt hizası, burun, kuyruk ucu)
#  - ağırlıklar: bacak bölgesi en yakın bacağa, gövde kemik zincirine (segment uzaklığı)
#  - animasyonlar: Idle (nefes, kafa, kuyruk), Walk (çapraz adım), Happy (kuyruk + zıplama),
#    Sniff (burun yerde)
# Çalıştırma: python3 -I tools/blender/kopek_rig.py <girdi.glb> <çıktı.glb> [bacak_oranı]
import bpy, sys, math
from mathutils import Vector, Matrix
args = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = args[0], args[1]
LEG_CUT = float(args[2]) if len(args) > 2 else 0.25
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
sc = bpy.context.scene
for o in list(sc.objects):
    if o.name.startswith("Icosphere"):
        bpy.data.objects.remove(o)

# ---- eski iskeleti göründüğü pozda uygula, sil
for o in sc.objects:
    o.select_set(False)
dg = bpy.context.evaluated_depsgraph_get()
# Modelin göründüğü pozda (ilk kare) dondurulur: kostüm parçaları gövdeyle hizalı kalır
sc.frame_set(1)
bpy.context.view_layer.update()
meshes = [o for o in sc.objects if o.type == 'MESH']
for o in meshes:
    mw = o.matrix_world.copy()
    for m in list(o.modifiers):
        if m.type == 'ARMATURE':
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier=m.name)
    o.parent = None
    o.matrix_world = mw
    o.vertex_groups.clear()
for a in [o for o in sc.objects if o.type in ('ARMATURE', 'EMPTY')]:
    bpy.data.objects.remove(a)
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# ---- şekil ölçümü
pts = []
for o in meshes:
    pts += [v.co.copy() for v in o.data.vertices]
lo = Vector([min(p[k] for p in pts) for k in range(3)])
hi = Vector([max(p[k] for p in pts) for k in range(3)])
H = hi.z - lo.z
L = hi.y - lo.y
W = hi.x - lo.x
low = [p for p in pts if p.z < lo.z + H * LEG_CUT]
cy = sum(p.y for p in low) / len(low)
quads = {"FL": [], "FR": [], "HL": [], "HR": []}
for p in low:
    quads[("F" if p.y < cy else "H") + ("L" if p.x > 0 else "R")].append(p)
feet = {}
for k, q in quads.items():
    if not q:
        q = low
    feet[k] = Vector((sum(p.x for p in q) / len(q), sum(p.y for p in q) / len(q), lo.z))
fy = (feet["FL"].y + feet["FR"].y) / 2
hy = (feet["HL"].y + feet["HR"].y) / 2
mid = [p for p in pts if abs(p.y - (fy + hy) / 2) < L * 0.08 and abs(p.x) < W * 0.25]
belly = min(p.z for p in mid)
back = max(p.z for p in mid)
spine_z = belly + (back - belly) * 0.55
leg_top = belly + (back - belly) * 0.25
head_pts = [p for p in pts if p.y < fy - L * 0.06 and p.z > spine_z]
if len(head_pts) < 20:
    head_pts = [p for p in pts if p.y < fy]
nose = min(head_pts, key=lambda p: p.y)
head_c = sum(head_pts, Vector()) / len(head_pts)
tail_pts = [p for p in pts if p.y > hy + L * 0.04 and p.z > belly]
tail_tip = max(tail_pts, key=lambda p: p.y) if tail_pts else Vector((0, hi.y, spine_z))
print("ÖLÇÜ H %.3f L %.3f karın %.3f sırt %.3f ön %.3f arka %.3f" % (H, L, belly, back, fy, hy))

# ---- iskelet
arm_d = bpy.data.armatures.new("Iskelet")
arm = bpy.data.objects.new("Iskelet", arm_d)
sc.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
eb = arm_d.edit_bones
X = Vector((1, 0, 0))

def bone(name, h, t, parent=None, connect=False):
    b = eb.new(name)
    b.head = h
    b.tail = t
    d = (t - h).normalized()
    z = X.cross(d)
    if z.length < 1e-4:
        z = Vector((0, 0, 1))
    b.align_roll(z)
    if parent:
        b.parent = eb[parent]
        b.use_connect = connect
    return b

s = L * 0.02
bone("Kok", Vector((0, (fy + hy) / 2, lo.z)), Vector((0, (fy + hy) / 2 - L * 0.2, lo.z)))
pel = Vector((0, hy, spine_z))
chest = Vector((0, fy, spine_z))
spn = (pel + chest) / 2
bone("Kalca", pel, spn + Vector((0, s, 0)), "Kok")
bone("Sirt", spn + Vector((0, s, 0)), spn - Vector((0, L * 0.1, 0)), "Kalca", True)
bone("Gogus", spn - Vector((0, L * 0.1, 0)), chest, "Sirt", True)
neck_top = Vector((0, (fy + head_c.y) / 2, (spine_z + head_c.z) / 2 + (head_c.z - spine_z) * 0.2))
bone("Boyun", chest, neck_top, "Gogus", True)
bone("Kafa", neck_top, Vector((0, nose.y, nose.z)), "Boyun", True)
tb = Vector((0, hy + L * 0.04, spine_z + (back - spine_z) * 0.4))
tm = (tb + tail_tip) / 2
bone("Kuyruk1", tb, tm, "Kalca")
bone("Kuyruk2", tm, Vector((tail_tip.x * 0.0, tail_tip.y, tail_tip.z)), "Kuyruk1", True)
legs = {}
for k, f in feet.items():
    front = k[0] == "F"
    top = Vector((f.x * 0.85, f.y, leg_top))
    knee = Vector((f.x, f.y + (L * 0.025 if front else -L * 0.03), lo.z + (leg_top - lo.z) * 0.45))
    ank = Vector((f.x, f.y, lo.z + (leg_top - lo.z) * 0.12))
    toe = Vector((f.x, f.y - L * 0.05, lo.z))
    p = "Gogus" if front else "Kalca"
    bone(k + "_Ust", top, knee, p)
    bone(k + "_Alt", knee, ank, k + "_Ust", True)
    bone(k + "_Pati", ank, toe, k + "_Alt", True)
    legs[k] = [k + "_Ust", k + "_Alt", k + "_Pati"]
segs = {b.name: (b.head.copy(), b.tail.copy()) for b in eb}
bpy.ops.object.mode_set(mode='OBJECT')

# ---- ağırlıklar
def seg_d(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (a + ab * t - p).length

BODY = ["Kalca", "Sirt", "Gogus", "Boyun", "Kafa", "Kuyruk1", "Kuyruk2"]
for o in meshes:
    for n in segs:
        if n != "Kok":
            o.vertex_groups.new(name=n)
    for v in o.data.vertices:
        p = v.co
        ws = {}
        in_leg = p.z < leg_top and head_c.y < p.y and not (p.y > hy + L * 0.06 and p.z > belly)
        if in_leg:
            k = min(feet, key=lambda q: (Vector((feet[q].x, feet[q].y)) - Vector((p.x, p.y))).length)
            for n in legs[k]:
                ws[n] = 1.0 / (seg_d(p, *segs[n]) + 1e-4) ** 4
            blend = max(0.0, min(1.0, (p.z - (leg_top - (leg_top - lo.z) * 0.3)) / max((leg_top - lo.z) * 0.3, 1e-6)))
            tot = sum(ws.values())
            ws = {n: w / tot * (1 - blend) for n, w in ws.items()}
            ws["Gogus" if k[0] == "F" else "Kalca"] = blend
        else:
            ds = sorted(((seg_d(p, *segs[n]), n) for n in BODY))[:2]
            for d, n in ds:
                ws[n] = 1.0 / (d + 1e-4) ** 4
            tot = sum(ws.values())
            ws = {n: w / tot for n, w in ws.items()}
        for n, w in ws.items():
            if w > 0.001:
                o.vertex_groups[n].add([v.index], w, 'REPLACE')
    o.parent = arm
    md = o.modifiers.new("Armature", 'ARMATURE')
    md.object = arm

# ---- animasyonlar
FPS = 24
sc.render.fps = FPS
arm.animation_data_create()
pb = arm.pose.bones
for b in pb:
    b.rotation_mode = 'XYZ'

def act(name, frames, fn):
    a = bpy.data.actions.new(name)
    arm.animation_data.action = a
    for f in range(frames + 1):
        t = f / frames
        for b in pb:
            b.rotation_euler = (0, 0, 0)
            b.location = (0, 0, 0)
        fn(t)
        for b in pb:
            b.keyframe_insert("rotation_euler", frame=f + 1)
            b.keyframe_insert("location", frame=f + 1)
    tr = arm.animation_data.nla_tracks.new()
    tr.name = name
    st = tr.strips.new(name, 1, a)
    st.mute = False
    arm.animation_data.action = None
    return a

TAU = math.tau
R = lambda n, x=0.0, y=0.0, z=0.0: setattr(pb[n], "rotation_euler", (x, y, z))

def idle(t):
    br = math.sin(TAU * t * 2)
    R("Sirt", x=0.015 * br)
    R("Gogus", x=-0.02 * br)
    R("Boyun", x=0.03 * math.sin(TAU * t), z=0.12 * math.sin(TAU * t))
    R("Kafa", z=0.18 * math.sin(TAU * t + 0.6), x=0.04 * math.sin(TAU * t * 2))
    R("Kuyruk1", z=0.25 * math.sin(TAU * t * 2))
    R("Kuyruk2", z=0.3 * math.sin(TAU * t * 2 - 0.8))

def walk(t):
    ph = {"FL": 0.0, "HR": 0.0, "FR": 0.5, "HL": 0.5}
    for k, p in ph.items():
        a = TAU * (t + p)
        sw = math.sin(a)
        lift = max(0.0, math.sin(a + math.pi * 0.5))
        R(k + "_Ust", x=-0.42 * sw)
        R(k + "_Alt", x=(0.55 if k[0] == "F" else -0.55) * lift)
        R(k + "_Pati", x=0.35 * lift)
    pb["Kok"].location = (0, 0, abs(math.sin(TAU * t)) * H * 0.02)
    R("Kalca", y=0.05 * math.sin(TAU * t))
    R("Gogus", y=-0.05 * math.sin(TAU * t))
    R("Boyun", x=0.05 * math.sin(TAU * t * 2))
    R("Kuyruk1", z=0.2 * math.sin(TAU * t))
    R("Kuyruk2", z=0.25 * math.sin(TAU * t - 0.6))

def happy(t):
    R("Kuyruk1", z=0.6 * math.sin(TAU * t * 4), x=-0.3)
    R("Kuyruk2", z=0.7 * math.sin(TAU * t * 4 - 0.7))
    hop = max(0.0, math.sin(TAU * t * 2))
    pb["Kok"].location = (0, 0, hop * H * 0.06)
    R("Kalca", y=0.12 * math.sin(TAU * t * 4))
    R("Boyun", x=-0.12 * hop, z=0.1 * math.sin(TAU * t * 2))
    R("Kafa", x=-0.1 * hop)
    for k in ("FL", "FR"):
        R(k + "_Ust", x=-0.25 * hop)

def sniff(t):
    dn = min(1.0, math.sin(math.pi * t) * 1.6)
    R("Gogus", x=0.12 * dn)
    R("Boyun", x=0.55 * dn, z=0.25 * math.sin(TAU * t * 2) * dn)
    R("Kafa", x=0.35 * dn, z=0.15 * math.sin(TAU * t * 6) * dn)
    for k in ("FL", "FR"):
        R(k + "_Ust", x=0.18 * dn)
        R(k + "_Alt", x=-0.25 * dn)
    R("Kuyruk1", z=0.3 * math.sin(TAU * t * 3))

act("Idle", 48, idle)
act("Walk", 24, walk)
act("Happy", 24, happy)
act("Sniff", 72, sniff)
for b in pb:
    b.rotation_euler = (0, 0, 0)
    b.location = (0, 0, 0)

for o in sc.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True,
                          export_animations=True, export_skins=True, export_animation_mode='NLA_TRACKS',
                          export_force_sampling=True)
print("OK", OUT, "kemik", len(pb))
