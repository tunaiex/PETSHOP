# Kullanıcının AegeanEats-Kargo.blend panelvanını oyuna aktarır. Geometri ve malzemeler
# OLDUĞU GİBİ kalır (sadeleştirme yok); sadece çizim çağrısı azalsın diye parçalar birleşir:
#  - gövde: hareketsiz tüm parçalar tek obje (malzeme başına bir yüzey)
#  - 4 tekerlek: lastik, jant, bijon, kanal... her tekerlek kendi merkezinde dönen tek obje
#    (Teker_OnSol / Teker_OnSag / Teker_ArkaSol / Teker_ArkaSag)
#  - arka kapılar: menteşe eksenleri (boş nesne) ve kullanıcının açılma animasyonları korunur
#  - kamera, ışıklar, stüdyo fonu, softbox silinir
# Ön yön: Blender -X (oyunda DeliveryVan modele göre döndürür).
# Çalıştırma: python3 -I tools/blender/kargo_araci_oyun.py <AegeanEats-Kargo.blend> <çıktı.glb>
import bpy, sys
from mathutils import Vector
SRC, OUT = sys.argv[-2], sys.argv[-1]
bpy.ops.wm.open_mainfile(filepath=SRC)
sc = bpy.context.scene
for o in list(sc.objects):
    if o.type in ('CAMERA', 'LIGHT') or o.name.startswith("Sonsuz fon") or o.name.startswith("Tavan softbox"):
        bpy.data.objects.remove(o, do_unlink=True)

def wcenter(o):
    bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
    return sum(bb, Vector()) / 8

# Eğrileri meshe çevir (logo dalgaları, kemer, fitil...)
for o in list(sc.objects):
    if o.type in ('CURVE', 'FONT'):
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.convert(target='MESH')

# Değiştiricileri uygula (bevel, weighted normal): görünüm aynı kalır
for o in list(sc.objects):
    if o.type == 'MESH' and o.modifiers:
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            try:
                bpy.ops.object.modifier_apply(modifier=m.name)
            except RuntimeError:
                pass

def under(o, root):
    p = o.parent
    while p:
        if p == root:
            return True
        p = p.parent
    return False

doors = [bpy.data.objects["Sol arka kapı menteşe ekseni"], bpy.data.objects["Sağ arka kapı menteşe ekseni"]]
tires = [bpy.data.objects[n] for n in ("Radyal ticari lastik", "Radyal ticari lastik.001", "Radyal ticari lastik.002", "Radyal ticari lastik.003")]
WHEEL_KEYS = ("lastik", "jant", "bijon", "göbek", "sırt kanalı", "lastik kanalı")
wheel_names = {}
for t in tires:
    c = wcenter(t)
    nm = ("Teker_On" if c.x < 0 else "Teker_Arka") + ("Sol" if c.y < 0 else "Sag")
    wheel_names[t.name] = (nm, c)

groups = {"Govde": []}
for d in doors:
    groups[d.name] = []
for nm, c in wheel_names.values():
    groups[nm] = []
for o in sc.objects:
    if o.type != 'MESH':
        continue
    door = next((d for d in doors if under(o, d)), None)
    if door:
        groups[door.name].append(o)
        continue
    low = o.name.lower()
    if any(k in low for k in WHEEL_KEYS):
        c = wcenter(o)
        best = min(wheel_names.values(), key=lambda w: (w[1] - c).length)
        if (best[1] - c).length < 0.5:
            groups[best[0]].append(o)
            continue
    groups["Govde"].append(o)

def join(objs, name):
    if not objs:
        return None
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    r = bpy.context.active_object; r.name = name
    return r

body = join(groups["Govde"], "Govde")
for d in doors:
    join(groups[d.name], d.name + " parca")      # menteşenin çocuğu olarak kalır
for nm, c in wheel_names.values():
    w = join(groups[nm], nm)
    if w:
        w.parent = None
        bpy.ops.object.select_all(action='DESELECT'); w.select_set(True); bpy.context.view_layer.objects.active = w
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        sc.cursor.location = c
        bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
tris = 0; objs = 0
for o in sc.objects:
    if o.type == 'MESH':
        objs += 1
        tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True,
                          export_apply=False, export_animations=True, export_animation_mode='ACTIONS')
print("OK kargo", "tris", tris, "obje", objs, "gruplar", {k: len(v) for k, v in groups.items()})
