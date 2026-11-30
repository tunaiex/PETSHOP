# Türk mahallesi apartmanları: zemin katta dükkân, üstte balkonlu katlar, çatı parapeti.
# Çalıştırma: python3 -I tools/blender/apartman.py <çıktı_klasörü>
# Her varyant ayrı GLB: apartman_a..d. Ön cephe Blender -Y = Godot +Z, taban merkezi orijinde.
# Malzeme adları Godot tarafında kullanılır: "Pencere" (gece ışıkları shader'ı), "Tabela" (dükkân tabelası).
import bpy, bmesh, math, sys, os, random
from mathutils import Vector
OUT = sys.argv[-1]
os.makedirs(OUT, exist_ok=True)


def mat(n, col, r, m=0.0):
    t = bpy.data.materials.new(n); t.use_nodes = True; b = t.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    return t


objs = []
def box(name, size, loc, m, bev=0.0):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bev > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bev, min(size) * 0.45), segments=1, affect='EDGES', profile=0.5)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    me.materials.append(m)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); objs.append(o); return o


def building(name, W, floors, wall_col, seed, shop_col):
    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True); objs.clear()
    D = 9.0
    GF = 3.6        # zemin kat (dükkân)
    FH = 2.9        # normal kat
    H = GF + floors * FH
    wall = mat("Siva", wall_col, 0.9)
    trim = mat("Silme", (0.86, 0.85, 0.82), 0.7)
    stone = mat("Mermer", (0.55, 0.53, 0.5), 0.5)
    win = mat("Pencere", (0.12, 0.14, 0.16), 0.08)
    pvc = mat("PVC", (0.92, 0.92, 0.9), 0.4)
    rail = mat("Korkuluk", (0.15, 0.15, 0.16), 0.45, 1.0)
    shopglass = mat("Vitrin", (0.08, 0.1, 0.12), 0.05)
    sign = mat("Tabela", shop_col, 0.5)
    awning = mat("Tente", (shop_col[0] * 0.8, shop_col[1] * 0.8, shop_col[2] * 0.8), 0.85)
    roof = mat("Cati", (0.45, 0.22, 0.16), 0.8)
    shutter = mat("Kepenk", (0.55, 0.56, 0.57), 0.5, 1.0)
    # Gövde
    box("Govde", (W, D, H - GF), (0, 0, GF + (H - GF) / 2), wall)
    # Zemin kat: mermer kaplama, vitrin, tabela, tente
    # Zemin kat: içi boş dükkânlar (vitrin arkasına oyunda iç mekân konur, 2,6 m derinlik)
    REC = 2.7
    box("ZeminArka", (W + 0.04, D - REC + 0.02, GF), (0, (REC) / 2 + 0.01, GF / 2), stone)
    box("ZeminTavan", (W + 0.04, REC, 0.12), (0, -D / 2 + REC / 2, GF - 0.06), stone)
    box("ZeminTaban", (W + 0.04, REC, 0.06), (0, -D / 2 + REC / 2, 0.03), stone)
    box("VitrinUstu", (W + 0.04, 0.2, GF - 2.55), (0, -D / 2 + 0.1, 2.55 + (GF - 2.55) / 2), stone)
    FY = -D / 2 - 0.03
    nshop = max(1, int(W // 5))
    sw = W / nshop
    for i in range(nshop + 1):
        px = -W / 2 + sw * i
        pw = 0.8 if 0 < i < nshop else 0.42
        box("Ayak", (pw, REC, 2.55), (px + (pw / 2 if i == 0 else (-pw / 2 if i == nshop else 0)), -D / 2 + REC / 2, 2.55 / 2), stone)
    for i in range(nshop):
        cx = -W / 2 + sw * (i + 0.5)
        box("Vitrin", (sw - 0.8, 0.06, 2.4), (cx, FY, 1.35), shopglass)
        box("VitrinCerceve", (sw - 0.7, 0.08, 0.08), (cx, FY - 0.01, 2.58), rail)
        box("Tabela", (sw - 0.5, 0.18, 0.62), (cx, FY - 0.08, 3.0), sign, 0.02)
        if random.random() < 0.6:
            t = box("Tente", (sw - 0.6, 1.1, 0.06), (cx, FY - 0.55, 2.68), awning)
            t.rotation_euler.x = math.radians(-14)
        if random.random() < 0.3:
            box("Kepenk", (sw - 0.8, 0.08, 2.4), (cx, FY - 0.04, 1.35), shutter)
    # Katlar
    nwin = max(2, int(W // 2.6))
    ww = W / nwin
    for f in range(floors):
        z0 = GF + f * FH
        box("KatSilme", (W + 0.12, 0.14, 0.14), (0, FY - 0.04, z0 + 0.05), trim)
        bal = f % 1 == 0
        for i in range(nwin):
            cx = -W / 2 + ww * (i + 0.5)
            wide = (i % 2 == 0)
            pw = 1.5 if wide else 1.1
            ph = 2.15 if (wide and bal) else 1.4
            pz = z0 + (0.15 + ph / 2 if ph > 2 else 1.55)
            box("PencereCam", (pw - 0.12, 0.05, ph - 0.12), (cx, FY - 0.0, pz), win)
            box("PencereKasa", (pw, 0.08, 0.07), (cx, FY - 0.02, pz + ph / 2), pvc)
            box("PencereKasa", (pw, 0.08, 0.07), (cx, FY - 0.02, pz - ph / 2), pvc)
            box("PencereKasa", (0.07, 0.08, ph), (cx - pw / 2, FY - 0.02, pz), pvc)
            box("PencereKasa", (0.07, 0.08, ph), (cx + pw / 2, FY - 0.02, pz), pvc)
            box("PencereKayit", (0.05, 0.08, ph), (cx, FY - 0.02, pz), pvc)
            if ph < 2:
                box("Denizlik", (pw + 0.12, 0.18, 0.05), (cx, FY - 0.08, pz - ph / 2 - 0.03), trim)
            if wide and bal:
                # Balkon: döşeme + metal korkuluk + çiçek saksısı
                bw = pw + 0.6
                box("BalkonDoseme", (bw, 1.0, 0.14), (cx, FY - 0.5, z0 + 0.07), trim)
                box("KorkulukUst", (bw, 0.05, 0.05), (cx, FY - 0.98, z0 + 1.05), rail)
                box("KorkulukYan", (0.05, 1.0, 0.05), (cx - bw / 2, FY - 0.5, z0 + 1.05), rail)
                box("KorkulukYan", (0.05, 1.0, 0.05), (cx + bw / 2, FY - 0.5, z0 + 1.05), rail)
                n = int(bw / 0.12)
                for k in range(n + 1):
                    x = cx - bw / 2 + k * bw / n
                    box("Cubuk", (0.02, 0.02, 0.92), (x, FY - 0.98, z0 + 0.6), rail)
                for sx in (-1, 1):
                    n2 = 8
                    for k in range(n2):
                        y = FY - k * 1.0 / n2
                        box("Cubuk", (0.02, 0.02, 0.92), (cx + sx * bw / 2, y, z0 + 0.6), rail)
                if random.random() < 0.5:
                    box("Saksi", (0.4, 0.2, 0.22), (cx + random.uniform(-0.4, 0.4), FY - 0.85, z0 + 0.25), roof)
                    box("Cicek", (0.36, 0.16, 0.18), (cx, FY - 0.85, z0 + 0.42), mat("Yaprak", (0.18, 0.38, 0.14), 0.9))
            # Klima dış ünitesi ara sıra
            if not wide and random.random() < 0.35:
                box("Klima", (0.8, 0.3, 0.55), (cx, FY - 0.16, z0 + 0.45), pvc, 0.02)
    # Çatı: parapet + kiremit çatı
    box("Parapet", (W + 0.1, D + 0.1, 0.5), (0, 0, H + 0.25), trim)
    rb = bmesh.new()
    v = [rb.verts.new(p) for p in [(-W / 2, -D / 2, H + 0.5), (W / 2, -D / 2, H + 0.5), (W / 2, D / 2, H + 0.5), (-W / 2, D / 2, H + 0.5),
                                    (-W / 2 + 0.5, 0, H + 2.2), (W / 2 - 0.5, 0, H + 2.2)]]
    rb.faces.new((v[0], v[1], v[5], v[4])); rb.faces.new((v[2], v[3], v[4], v[5]))
    rb.faces.new((v[1], v[2], v[5])); rb.faces.new((v[3], v[0], v[4]))
    me = bpy.data.meshes.new("Cati"); rb.to_mesh(me); rb.free(); me.materials.append(roof)
    o = bpy.data.objects.new("Cati", me); bpy.context.scene.collection.objects.link(o); objs.append(o)
    # Çatıda çanak anten ve baca
    box("Baca", (0.5, 0.5, 1.2), (W / 2 - 1.2, 1.5, H + 2.0), mat("Tugla", (0.45, 0.25, 0.2), 0.9))
    # Yan cephelerde ara sıra küçük pencereler
    for sx in (-1, 1):
        for f in range(floors):
            if random.random() < 0.5:
                box("YanPencere", (0.05, 0.9, 1.1), (sx * (W / 2 + 0.01), random.uniform(-2, 2), GF + f * FH + 1.5), win)
    # Birleştir ve dışa aktar
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.join()
    ob = bpy.context.active_object; ob.name = name
    # Malzeme birleştir (aynı adlı kopyalar .001)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
    print("OK", name, sum(len(p.vertices) - 2 for p in ob.data.polygons), "tris", "H=%.1f" % H)


building("apartman_a", 10.0, 4, (0.88, 0.82, 0.7), 1, (0.75, 0.12, 0.1))     # krem, kırmızı tabela (fırın)
building("apartman_b", 8.0, 5, (0.86, 0.68, 0.62), 2, (0.1, 0.45, 0.25))     # pembe, yeşil tabela (eczane)
building("apartman_c", 12.0, 3, (0.78, 0.8, 0.78), 3, (0.12, 0.25, 0.55))    # gri, mavi tabela (bakkal)
building("apartman_d", 9.0, 6, (0.9, 0.78, 0.52), 4, (0.85, 0.55, 0.1))      # hardal, turuncu tabela
