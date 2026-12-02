# Tırnak kesme mini oyunu için yakın çekim köpek patisi (sol ön ayak).
# Organik şekil: elipsoit ve konilerin yumuşak birleşimi (SDF) -> marching cubes -> Blender'da
# sadeleştirme. Blok/kutu parça yok.
#
# Parçalar (hepsi tek GLB içinde ayrı nesne):
#   pati_govde   : tüylü deri (Godot'da kabuk/shell tüy shader'ı giydirilir).
#                  Köşe rengi R = tüy uzunluğu çarpanı (taban ve parmak araları kısa tüy)
#   pati_yastik  : 4 parmak yastığı + kalp biçimli taban yastığı + bilek (karpal) yastığı
#   tirnak_0..3  : dört parmak tırnağı, tirnak_4 : çiy tırnağı (bacağın iç yanı)
#   damar_0..4   : tırnağın içindeki canlı damar (pembe)
# Tırnaklar kendi yerel ekseninde: kök orijinde, eğri yerel YZ düzleminde (-Y ileri, -Z aşağı).
# UV.x = tırnak boyunca konum t (0 kök, 1 uç). Eğri formülü pati_tirnak.json'da, Godot aynı
# formülle kesim düzlemini hesaplar.
#
# Çalıştırma: python3 tools/blender/kopek_pati.py <proje kökü>
import bpy, bmesh, sys, os, math, json
import numpy as np
from mathutils import Vector, Matrix
from skimage.measure import marching_cubes
from scipy.spatial import cKDTree
from PIL import Image

ROOT = sys.argv[-1]
OUT = os.path.join(ROOT, "assets", "models", "bakim")
os.makedirs(OUT, exist_ok=True)

VOX = 0.0005  # 0.5 mm


# ---------------------------------------------------------------- SDF yardımcıları
def grid(lo, hi):
    xs = np.arange(lo[0], hi[0], VOX, dtype=np.float32)
    ys = np.arange(lo[1], hi[1], VOX, dtype=np.float32)
    zs = np.arange(lo[2], hi[2], VOX, dtype=np.float32)
    X, Y, Z = np.meshgrid(xs, ys, zs, indexing="ij")
    return X, Y, Z, np.array(lo, np.float32)


def ell(P, c, r, rotz=0.0):
    X, Y, Z = P
    x, y, z = X - c[0], Y - c[1], Z - c[2]
    if rotz:
        cs, sn = math.cos(rotz), math.sin(rotz)
        x, y = cs * x + sn * y, -sn * x + cs * y
    k0 = np.sqrt((x / r[0]) ** 2 + (y / r[1]) ** 2 + (z / r[2]) ** 2)
    k1 = np.sqrt((x / r[0] ** 2) ** 2 + (y / r[1] ** 2) ** 2 + (z / r[2] ** 2) ** 2) + 1e-9
    return k0 * (k0 - 1.0) / k1


def round_cone(P, a, b, ra, rb):
    X, Y, Z = P
    a = np.array(a, np.float32); b = np.array(b, np.float32)
    ba = b - a; L2 = float(ba @ ba)
    px, py, pz = X - a[0], Y - a[1], Z - a[2]
    t = np.clip((px * ba[0] + py * ba[1] + pz * ba[2]) / L2, 0, 1)
    dx, dy, dz = px - ba[0] * t, py - ba[1] * t, pz - ba[2] * t
    return np.sqrt(dx * dx + dy * dy + dz * dz) - (ra + (rb - ra) * t)


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def smax(a, b, k):
    return -smin(-a, -b, k)


def noise3(P, scale, amp, seed):
    # düşük frekanslı organik bozulma (birkaç sinüs toplamı, deri kıvrımları için)
    X, Y, Z = P
    rng = np.random.default_rng(seed)
    out = np.zeros_like(X)
    for _ in range(6):
        d = rng.normal(size=3); d /= np.linalg.norm(d)
        ph = rng.random() * 6.28
        f = scale * (0.6 + rng.random())
        out += np.sin((X * d[0] + Y * d[1] + Z * d[2]) * f + ph)
    return out * (amp / 6.0)


# ---------------------------------------------------------------- yerleşim
# Parmaklar: dıştan içe. x>0 tarafı iç (medial), çiy tırnağı orada.
TOES = [  # (x, y, z, dönüş)
    (-0.0262, -0.0150, 0.0150, math.radians(-22)),
    (-0.0094, -0.0285, 0.0158, math.radians(-6)),
    (0.0094, -0.0285, 0.0158, math.radians(6)),
    (0.0262, -0.0150, 0.0150, math.radians(22)),
]
TOE_R = (0.0112, 0.0142, 0.0140)


def body_sdf(P):
    d = ell(P, (0, 0.006, 0.025), (0.031, 0.029, 0.021))
    leg = round_cone(P, (0, 0.012, 0.035), (0, 0.030, 0.175), 0.0235, 0.0215)
    d = smin(d, leg, 0.016)
    toes = None
    for (x, y, z, rz) in TOES:
        t = ell(P, (x, y, z), TOE_R, rz)
        # eklem tümseği (parmağın üst-arkası)
        kn = ell(P, (x * 0.93, y + 0.0065, z + 0.0075), (0.0078, 0.0085, 0.0075), rz)
        t = smin(t, kn, 0.004)
        toes = t if toes is None else smin(toes, t, 0.0022)
    d = smin(d, toes, 0.0075)
    # çiy parmağı (bacağın iç yanında küçük tümsek)
    dew = ell(P, (0.0218, 0.0085, 0.056), (0.0072, 0.0078, 0.0098))
    d = smin(d, dew, 0.0045)
    # zemin altını kes, hafif deri dalgası
    d = smax(d, -(P[2] - 0.0012), 0.002)
    d = d + noise3(P, 520.0, 0.00035, 3)
    return d


def pad_sdf(P):
    pads = None
    for (x, y, z, rz) in TOES:
        p = ell(P, (x * 1.0, y + 0.0015, 0.0055), (0.0080, 0.0088, 0.0058), rz)
        pads = p if pads is None else np.minimum(pads, p)
    # kalp biçimli taban (metakarpal) yastığı: ön sivri, arkada iki lob
    m = ell(P, (0, 0.0075, 0.0072), (0.0195, 0.0130, 0.0082))
    m = smin(m, ell(P, (0, -0.0035, 0.0068), (0.0098, 0.0085, 0.0068)), 0.005)
    m = smin(m, ell(P, (-0.0085, 0.0165, 0.0080), (0.0105, 0.0085, 0.0078)), 0.005)
    m = smin(m, ell(P, (0.0085, 0.0165, 0.0080), (0.0105, 0.0085, 0.0078)), 0.005)
    m = smax(m, -ell(P, (0, 0.0235, 0.004), (0.0026, 0.004, 0.012)), 0.002)  # arka çentik
    pads = np.minimum(pads, m)
    # bilek (karpal) yastığı: bacağın arkasında, yukarıda
    c = ell(P, (0, 0.0395, 0.074), (0.0085, 0.0058, 0.0092))
    pads = np.minimum(pads, c)
    pads = smax(pads, -(P[2] + 0.0004), 0.0015)  # tabanı hafif düzle (yere basma izi)
    return pads


def mc_mesh(name, sdf_fn, lo, hi):
    X, Y, Z, o = grid(lo, hi)
    d = sdf_fn((X, Y, Z))
    v, f, n, _ = marching_cubes(d, 0.0, spacing=(VOX, VOX, VOX))
    v = v + o
    me = bpy.data.meshes.new(name)
    me.from_pydata(v.tolist(), [], f[:, ::-1].tolist())
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def decimate_smooth(ob, ratio, smooth_iter=4):
    md = ob.modifiers.new("dec", "DECIMATE"); md.ratio = ratio
    sm = ob.modifiers.new("sm", "SMOOTH"); sm.iterations = smooth_iter; sm.factor = 0.5
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev)
    old = ob.data
    ob.modifiers.clear()
    ob.data = me
    bpy.data.meshes.remove(old)
    for p in me.polygons:
        p.use_smooth = True
    return ob


# ---------------------------------------------------------------- tırnak eğrisi
def nail_curve(s, R, phi0):
    """yay boyu s (m) için yerel nokta ve teğet. -Y ileri, -Z aşağı."""
    phi = phi0 + s / R
    y = -R * (math.sin(phi) - math.sin(phi0))
    z = R * (math.cos(phi) - math.cos(phi0))
    tan = Vector((0, -math.cos(phi), -math.sin(phi)))
    return Vector((0, y, z)), tan


def loft_nail(name, L, R, phi0, w0, quick=None, tip_round=0.0021):
    """tırnak (veya damar) gövdesi. quick=(tq) verilirse damar: t<=tq, ince."""
    NS, NR = 48, 20
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rings = []
    tmax = 1.0 if quick is None else quick
    for i in range(NS + 1):
        t = tmax * i / NS
        p, tan = nail_curve(t * L, R, phi0)
        side = Vector((1, 0, 0))
        up = tan.cross(side).normalized()  # dorsal yön
        if quick is None:
            w = w0 * (1 - t) ** 0.45 + tip_round
            h = w * 1.35
        else:
            # damar: kökte tırnağın ~%45'i, ucuna doğru yuvarlak biter
            f = math.sqrt(max(0.0, 1 - (i / NS) ** 2.2))
            w = (w0 * (1 - t) ** 0.58) * 0.42 * f + 1e-5
            h = w * 1.25
            p = p - up * (w0 * (1 - t) ** 0.58) * 0.08  # biraz ventrale yakın
        ring = []
        for j in range(NR):
            a = 2 * math.pi * j / NR
            ca, sa = math.cos(a), math.sin(a)
            # sırtı yuvarlak, alt yüzü hafif içbükey (oluk) kesit
            yy = sa * h * 0.5
            if sa < 0:
                yy = yy * 0.55 + (h * 0.07) * (1 - abs(ca)) * (t if quick is None else 0)
            xx = ca * w * 0.5 * (1.0 if sa >= 0 else 0.92)
            ring.append(bm.verts.new(p + side * xx + up * yy))
        rings.append(ring)
    bm.verts.ensure_lookup_table()
    for i in range(NS):
        for j in range(NR):
            a, b = rings[i][j], rings[i][(j + 1) % NR]
            c, d = rings[i + 1][(j + 1) % NR], rings[i + 1][j]
            f = bm.faces.new((a, b, c, d))
            for lp, (uu, vv) in zip(f.loops, ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))):
                lp[uv].uv = (tmax * uu / NS, vv / NR)
    # uç ve kök kapakları
    tip = bm.verts.new(nail_curve(tmax * L + tip_round * 0.6, R, phi0)[0])
    for j in range(NR):
        f = bm.faces.new((rings[-1][j], rings[-1][(j + 1) % NR], tip))
        for lp in f.loops:
            lp[uv].uv = (tmax, 0.5)
    base = bm.verts.new(Vector((0, 0.0005, 0)))
    for j in range(NR):
        f = bm.faces.new((rings[0][(j + 1) % NR], rings[0][j], base))
        for lp in f.loops:
            lp[uv].uv = (0.0, 0.5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


# ---------------------------------------------------------------- dokular
def pad_normal_png(path, res=512, n_cells=900, seed=7):
    """tabandaki pürüzlü 'kaldırım taşı' papilla dokusu (döşenebilir)."""
    rng = np.random.default_rng(seed)
    pts = rng.random((n_cells, 2))
    tree = cKDTree(pts, boxsize=1.0)
    g = (np.indices((res, res)).reshape(2, -1).T + 0.5) / res
    d, _ = tree.query(g, k=2)
    f1, f2 = d[:, 0], d[:, 1]
    cell = 1.0 / math.sqrt(n_cells)
    h = np.clip(1 - (f1 / (cell * 0.62)) ** 2, 0, 1) ** 0.7
    h *= np.clip((f2 - f1) / (cell * 0.18), 0, 1)  # hücre arası çatlak
    h = h.reshape(res, res)
    h += rng.random((res, res)) * 0.06
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    s = 5.0
    n = np.stack([-gx * s, -gy * s, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    img = ((n * 0.5 + 0.5) * 255).astype(np.uint8)
    # alfa = yükseklik (shader'da girintilere koyu/kir için)
    a = (np.clip(h, 0, 1) * 255).astype(np.uint8)[..., None]
    Image.fromarray(np.concatenate([img, a], -1), "RGBA").save(path)


# ---------------------------------------------------------------- inşa
bpy.ops.wm.read_factory_settings(use_empty=True)

body = mc_mesh("pati_govde", body_sdf, (-0.048, -0.050, -0.002), (0.048, 0.062, 0.178))
decimate_smooth(body, 0.10, 3)
pads = mc_mesh("pati_yastik", pad_sdf, (-0.034, -0.044, -0.003), (0.034, 0.050, 0.088))
decimate_smooth(pads, 0.22, 2)

# tüy uzunluğu çarpanı (köşe rengi R): taban ve parmak araları kısa, sırt ve bacak uzun
me = body.data
col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
vs = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", vs); vs = vs.reshape(-1, 3)
ns = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("normal", ns); ns = ns.reshape(-1, 3)
fur = np.ones(len(vs), np.float32)
fur *= np.clip((vs[:, 2] - 0.0035) / 0.006, 0.0, 1.0)           # taban tüysüz
low = np.clip((0.010 - vs[:, 2]) / 0.006, 0, 1)                 # yalnız tabana yakın yerde
fur *= 1.0 - low * np.clip(-ns[:, 2] * 1.6 - 0.3, 0.0, 1.0)            # aşağı bakan yüzler tüysüz
up = np.clip((vs[:, 2] - 0.05) / 0.08, 0, 1)                    # bacakta biraz daha uzun
fur = np.clip(fur * (1.0 + up * 0.35), 0, 1.35) / 1.35
cols = np.zeros((len(vs), 4), np.float32); cols[:, 0] = fur; cols[:, 3] = 1
col.data.foreach_set("color", cols.ravel())

nails_meta = []
NAIL = dict(L=0.0135, R=0.0220, phi0=math.radians(24), w0=0.0058, tq=0.55)
for i, (x, y, z, rz) in enumerate(TOES):
    L = NAIL["L"] * (1.07 if i in (1, 2) else 0.95)
    nail = loft_nail(f"tirnak_{i}", L, NAIL["R"], NAIL["phi0"], NAIL["w0"])
    quick = loft_nail(f"damar_{i}", L, NAIL["R"], NAIL["phi0"], NAIL["w0"], quick=NAIL["tq"])
    # kök: parmağın ön-üstünün biraz içinde
    fwd = Vector((math.sin(-rz) * 0, 0, 0))
    base_local = Vector((0, -TOE_R[1] * 0.72, TOE_R[2] * 0.22))
    base = Matrix.Rotation(-rz, 4, "Z") @ base_local + Vector((x, y, z))
    for o in (nail, quick):
        o.location = base
        o.rotation_euler = (0, 0, -rz)
    nails_meta.append(dict(ad=nail.name, L=L, R=NAIL["R"], phi0=NAIL["phi0"], w0=NAIL["w0"],
                           tq=NAIL["tq"], kok=list(base), donus_z=-rz))
# çiy tırnağı: küçük, iç yanda, aşağı-ileri kıvrık
dL = 0.0095
dew = loft_nail("tirnak_4", dL, 0.0085, math.radians(35), 0.0052)
dq = loft_nail("damar_4", dL, 0.0085, math.radians(35), 0.0052, quick=0.45)
dbase = Vector((0.0262, 0.0015, 0.0585))
for o in (dew, dq):
    o.location = dbase
    o.rotation_euler = (0, 0, math.radians(-35))
nails_meta.append(dict(ad="tirnak_4", L=dL, R=0.0085, phi0=math.radians(35), w0=0.0052, tq=0.45,
                       kok=list(dbase), donus_z=math.radians(-35)))

# malzemeler (Godot'da shader ile değiştirilecek, burada isim + önizleme renkleri)
def mat(name, rgba, rough):
    m = bpy.data.materials.new(name)
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = rgba
    b.inputs["Roughness"].default_value = rough
    return m

body.data.materials.append(mat("M_pati_deri", (0.55, 0.42, 0.32, 1), 0.7))
pads.data.materials.append(mat("M_pati_yastik", (0.06, 0.05, 0.05, 1), 0.55))
mn = mat("M_tirnak", (0.85, 0.80, 0.70, 1), 0.35)
mq = mat("M_damar", (0.85, 0.30, 0.35, 1), 0.5)
for ob in bpy.data.objects:
    if ob.name.startswith("tirnak_"):
        ob.data.materials.append(mn)
    elif ob.name.startswith("damar_"):
        ob.data.materials.append(mq)

pad_normal_png(os.path.join(OUT, "yastik_normal.png"))

stats = {o.name: len(o.data.polygons) for o in bpy.data.objects}
glb = os.path.join(OUT, "pati.glb")
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_yup=True,
                          export_apply=True, export_vertex_color="ACTIVE",
                          export_all_vertex_colors=False)
with open(os.path.join(OUT, "pati_tirnak.json"), "w") as f:
    json.dump({"tirnaklar": nails_meta, "not": "Blender Z-yukarı koordinatı; Godot'da (x, z, -y)"}, f, indent=1)
print("@@JSON@@", json.dumps({"tris": stats, "glb_kb": os.path.getsize(glb) // 1024,
                              "dim_body": list(body.dimensions)}))
