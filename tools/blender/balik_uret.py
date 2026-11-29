# Gerçekçi küçük akvaryum balıkları: neon tetra, lepistes (guppy), siyah moli, zebra danyo, diskus.
# Gövde kesitlerden örülür (loft), yüzgeçler ince yüzeylerdir; desen numpy ile dokuya boyanır
# (pul dokusu, renk geçişleri, göz, yüzgeç ışınları, saydam yüzgeç kenarları).
# Baş yönü glTF +Z (Blender -Y). Tek mesh + tek malzeme: oyundaki fish_tex.gdshader yüzdürür.
# Çalıştırma: python3 -I tools/blender/balik_uret.py <çıktı_klasörü> [tür]
import bpy, bmesh, math, sys, os
import numpy as np
from PIL import Image
OUT = sys.argv[-1] if not sys.argv[-1].startswith("-") else "."
ONLY = sys.argv[-2] if len(sys.argv) > 2 and not sys.argv[-2].endswith(".py") else ""
TW, TH = 1024, 512           # doku: x = boy (0..0.75 gövde, 0.75..1 yüzgeçler), y = çevre açısı
BODY_U = 0.75
rng = np.random.default_rng(5)

def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ---------------------------------------------------------------- tür tanımları
# H: gövde yüksekliği/boy, W: kalınlık/boy, peak: en kalın yer, ped: kuyruk sapı oranı
SPECIES = {
    "neon": dict(H=0.24, W=0.13, peak=0.38, ped=0.32, tail="fork", tail_len=0.30, dorsal=(0.48, 0.58, 0.12), anal=(0.52, 0.78, 0.09), adipose=True),
    "lepistes": dict(H=0.25, W=0.14, peak=0.35, ped=0.45, tail="fan", tail_len=0.58, dorsal=(0.50, 0.70, 0.22), anal=(0.55, 0.68, 0.10)),
    "moli": dict(H=0.34, W=0.17, peak=0.40, ped=0.50, tail="truncate", tail_len=0.36, dorsal=(0.36, 0.70, 0.26), anal=(0.55, 0.72, 0.13)),
    "zebra": dict(H=0.20, W=0.12, peak=0.40, ped=0.30, tail="fork", tail_len=0.32, dorsal=(0.50, 0.66, 0.11), anal=(0.52, 0.76, 0.10)),
    "diskus": dict(H=0.86, W=0.14, peak=0.45, ped=0.22, tail="round", tail_len=0.22, dorsal=(0.22, 0.92, 0.16), anal=(0.30, 0.92, 0.14), disc=True),
}


# ---------------------------------------------------------------- doku boyama
def paint(sp):
    u = np.linspace(0, 1, TW)[None, :].repeat(TH, 0)
    v = np.linspace(0, 1, TH)[:, None].repeat(TW, 1)
    t = u / BODY_U                       # gövdede 0 (burun) .. 1 (kuyruk sapı)
    a = v * 2 * np.pi
    c = np.cos(a)                        # +1 sırt, -1 karın
    side = np.abs(np.sin(a))
    col = np.zeros((TH, TW, 3)); alpha = np.ones((TH, TW))
    n1 = rng.random((TH, TW))
    # pul dokusu: ofsetli hücre deseni
    sx, sy = u * 120, v * 70
    sx = sx + 0.5 * (np.floor(sy) % 2)
    scale = np.sqrt((sx % 1 - 0.5) ** 2 + (sy % 1 - 0.5) ** 2)
    scale_shade = 1 - 0.12 * smooth(scale, 0.3, 0.5)
    if sp == "neon":
        base = np.array([0.62, 0.68, 0.66]); belly = np.array([0.88, 0.9, 0.88])
        col[:] = base * (0.75 + 0.25 * c[..., None]) * 0.8
        col = np.where((c < -0.2)[..., None], belly, col)
        stripe = smooth(c, 0.05, 0.18) * (1 - smooth(c, 0.42, 0.55)) * smooth(t, 0.08, 0.16) * (1 - smooth(t, 0.78, 0.92))
        blue = np.array([0.1, 0.55, 1.0]) * (0.85 + 0.3 * np.sin(u * 40)[..., None] * 0.2)
        col = col * (1 - stripe[..., None]) + blue * stripe[..., None]
        red = (1 - smooth(c, -0.05, 0.08)) * smooth(c, -0.85, -0.55) * smooth(t, 0.42, 0.52)
        col = col * (1 - red[..., None]) + np.array([0.85, 0.08, 0.05]) * red[..., None]
        back = smooth(c, 0.55, 0.9)
        col = col * (1 - back[..., None] * 0.6) + np.array([0.25, 0.28, 0.22]) * back[..., None] * 0.6
    elif sp == "lepistes":
        base = np.array([0.55, 0.55, 0.45])
        col[:] = base * (0.7 + 0.3 * c[..., None])
        col = np.where((c < -0.35)[..., None], np.array([0.85, 0.82, 0.72]), col)
        # erkek lepistesin renkli lekeleri (turuncu, mavi, siyah)
        for k in range(7):
            cu, cc = rng.uniform(0.35, 0.95), rng.uniform(-0.6, 0.6)
            rr = rng.uniform(0.04, 0.09)
            d = np.sqrt(((t - cu) * 1.0) ** 2 + ((c - cc) * 0.25) ** 2)
            m = 1 - smooth(d, rr * 0.6, rr)
            cl = [np.array([1.0, 0.45, 0.1]), np.array([0.1, 0.45, 0.95]), np.array([0.05, 0.05, 0.05]), np.array([0.95, 0.2, 0.3])][k % 4]
            col = col * (1 - m[..., None]) + cl * m[..., None]
    elif sp == "moli":
        col[:] = np.array([0.03, 0.03, 0.035]) * (0.8 + 0.4 * c[..., None])
        sheen = smooth(c, -0.2, 0.4) * 0.05
        col += np.array([0.02, 0.06, 0.04]) * sheen[..., None] * 8
    elif sp == "zebra":
        col[:] = np.array([0.85, 0.78, 0.5])
        stripes = 0.5 + 0.5 * np.cos(c * np.pi * 5.0)          # yatay mavi-altın şeritler
        st = smooth(stripes, 0.45, 0.6) * smooth(t, 0.12, 0.22) * (smooth(c, -0.8, -0.6)) * (1 - smooth(c, 0.75, 0.9))
        col = col * (1 - st[..., None]) + np.array([0.08, 0.18, 0.55]) * st[..., None]
        col = np.where((c < -0.75)[..., None], np.array([0.9, 0.88, 0.8]), col)
    elif sp == "diskus":
        col[:] = np.array([0.15, 0.62, 0.72])                   # turkuaz
        wav = np.sin((c * 12.0) + np.sin(t * 9.0) * 1.6)        # kırmızı-kahve dalgalı çizgiler
        m = smooth(wav, 0.25, 0.6)
        col = col * (1 - m[..., None]) + np.array([0.75, 0.25, 0.12]) * m[..., None]
        bars = smooth(np.cos(t * np.pi * 9) , 0.9, 1.0) * 0.15
        col *= (1 - bars)[..., None]
    col *= scale_shade[..., None]
    col *= (0.93 + 0.07 * n1)[..., None]
    # göz: siyah bebek, gümüş/kırmızı halka
    ec = 0.30 if sp != "diskus" else 0.25
    et = 0.10 if sp != "diskus" else 0.14
    for sgn in (1, -1):
        av = np.arccos(np.clip(ec, -1, 1))
        vv = (av if sgn > 0 else 2 * np.pi - av) / (2 * np.pi)
        d = np.sqrt(((u / BODY_U - et) * 6.0) ** 2 + ((v - vv) * 2.2) ** 2)
        es = 0.75 if sp == "diskus" else 1.0
        ring = 1 - smooth(d, 0.11 * es, 0.14 * es)
        pupil = 1 - smooth(d, 0.07 * es, 0.09 * es)
        ringc = np.array([0.85, 0.12, 0.08]) if sp in ("diskus", "neon") else (np.array([0.35, 0.3, 0.2]) if sp == "moli" else np.array([0.75, 0.72, 0.6]))
        col = col * (1 - ring[..., None]) + ringc * ring[..., None]
        col = col * (1 - pupil[..., None]) + np.array([0.02, 0.02, 0.02]) * pupil[..., None]
    # yüzgeç bölgesi (u > BODY_U): x = taban->uç, y = taban boyunca
    f = (u - BODY_U) / (1 - BODY_U)
    fin = u > BODY_U
    rays = 0.85 + 0.15 * np.cos(v * np.pi * 60)
    if sp == "neon" or sp == "zebra":
        fc = np.array([0.8, 0.82, 0.8]) if sp == "neon" else np.array([0.85, 0.8, 0.55]); fa = 0.55 - 0.15 * f
    elif sp == "lepistes":
        fc = np.stack([0.95 - 0.3 * f, 0.4 + 0.2 * np.sin(v * 9), 0.15 + 0.6 * f * (np.sin(v * 7) > 0)], -1)
        spots = (np.sin(f * 30) * np.sin(v * 40) > 0.75)
        fc = np.where(spots[..., None], np.array([0.05, 0.05, 0.08]), fc); fa = 0.95 - 0.2 * f
    elif sp == "moli":
        fc = np.array([0.04, 0.04, 0.05]); fa = 0.95
    else:
        fc = np.array([0.2, 0.55, 0.65]) * 0.8; fa = 0.85
        stri = smooth(np.sin(f * 18 + v * 4), 0.3, 0.7)
        fc = fc * (1 - stri[..., None] * 0.5) + np.array([0.7, 0.25, 0.1]) * stri[..., None] * 0.5
    fcol = np.broadcast_to(fc, col.shape) * rays[..., None]
    ragged = 1 - smooth(f, 0.88 + 0.08 * np.sin(v * 50), 1.0)
    col = np.where(fin[..., None], fcol, col)
    alpha = np.where(fin, np.clip(np.broadcast_to(fa, alpha.shape), 0, 1) * ragged, 1.0)
    img = np.dstack([np.clip(col, 0, 1), alpha])
    return (img * 255).astype(np.uint8)


# ---------------------------------------------------------------- geometri
def build(sp, p, tex_path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    L = 1.0
    NL, NA = 30, 20
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UV")
    rows = []
    def prof(t):
        pk = p["peak"]
        if p.get("disc"):
            h = math.sin(math.pi * min(t, 0.98)) ** 0.75
            h = max(h, p["ped"] * smooth_s(t, 0.85, 1.0))
        elif t < pk:
            h = (t / pk) ** 0.55
        else:
            q = (t - pk) / (1 - pk)
            h = 1 - (1 - p["ped"]) * q ** 1.3
        return h
    for i in range(NL + 1):
        t = i / NL
        tt = 0.012 + t * 0.988
        h = prof(tt) * p["H"] * L * 0.5
        w = prof(tt) * p["W"] * L * 0.5 * (1.0 if not p.get("disc") else 0.9)
        y = -L / 2 + t * L                    # Blender -Y = baş
        ring = []
        for j in range(NA):
            a = j / NA * 2 * math.pi
            x = w * math.sin(a)
            z = h * math.cos(a) * (1.0 if math.cos(a) > 0 else 0.92)
            ring.append(bm.verts.new((x, y, z)))
        rows.append(ring)
    for i in range(NL):
        for j in range(NA):
            j2 = (j + 1) % NA
            f = bm.faces.new((rows[i][j], rows[i][j2], rows[i + 1][j2], rows[i + 1][j]))
            for lp, (ii, jj) in zip(f.loops, [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]):
                lp[uv].uv = (ii / NL * BODY_U * 0.995, 1 - jj / NA)
    # burun ucu kapağı
    tip = bm.verts.new((0, -L / 2 - 0.006, 0))
    for j in range(NA):
        j2 = (j + 1) % NA
        f = bm.faces.new((tip, rows[0][j2], rows[0][j]))
        for lp in f.loops:
            lp[uv].uv = (0.003, 1 - j / NA)
    # yüzgeç: taban noktaları (tb) ve uç noktaları (te) arasında 3 sıralı şerit; uv yüzgeç bölgesine
    def fin(base_pts, tip_pts, vofs):
        n = len(base_pts)
        prev = [bm.verts.new(b) for b in base_pts]
        for r in (1, 2, 3):
            k = r / 3
            cur = [bm.verts.new(tuple(base_pts[i][c] * (1 - k) + tip_pts[i][c] * k for c in range(3))) for i in range(n)]
            for i in range(n - 1):
                f = bm.faces.new((prev[i], prev[i + 1], cur[i + 1], cur[i]))
                for lp, (kk, ii) in zip(f.loops, [(k - 1 / 3, i), (k - 1 / 3, i + 1), (k, i + 1), (k, i)]):
                    lp[uv].uv = (BODY_U + 0.005 + kk * (1 - BODY_U - 0.01), vofs[0] + (vofs[1] - vofs[0]) * ii / (n - 1))
            prev = cur
    yend = L / 2
    ph = prof(1.0) * p["H"] * 0.5
    # kuyruk yüzgeci
    tl = p["tail_len"] * L
    N = 9
    base = [(0, yend - 0.01, -ph + 2 * ph * i / (N - 1)) for i in range(N)]
    tips = []
    for i in range(N):
        s = -1 + 2 * i / (N - 1)                        # -1 alt .. +1 üst
        if p["tail"] == "fork":
            r = tl * (0.55 + 0.45 * abs(s) ** 1.4); spread = 1.6
        elif p["tail"] == "fan":
            r = tl * (0.85 + 0.15 * math.cos(s * 1.2)); spread = 1.9
        elif p["tail"] == "truncate":
            r = tl * (0.9 + 0.1 * abs(s)); spread = 1.4
        else:
            r = tl * (0.9 - 0.15 * abs(s)); spread = 1.3
        tips.append((0, yend + r, s * ph * spread + s * r * 0.35 * spread))
    fin(base, tips, (0.0, 0.25))
    # sırt yüzgeci
    d0, d1, dh = p["dorsal"]
    n = 7
    bp = []; tp = []
    for i in range(n):
        t = d0 + (d1 - d0) * i / (n - 1)
        y = -L / 2 + t * L
        z = prof(t) * p["H"] * 0.5 * 0.97
        bp.append((0, y, z))
        hh = dh * L * (0.4 + 0.6 * math.sin(math.pi * (0.15 + 0.85 * i / (n - 1))))
        tp.append((0, y + hh * 0.55, z + hh))
    fin(bp, tp, (0.27, 0.5))
    # anal yüzgeç
    a0, a1, ah = p["anal"]
    bp = []; tp = []
    for i in range(n):
        t = a0 + (a1 - a0) * i / (n - 1)
        y = -L / 2 + t * L
        z = -prof(t) * p["H"] * 0.5 * 0.9
        bp.append((0, y, z))
        hh = ah * L * (0.5 + 0.5 * math.sin(math.pi * (0.1 + 0.9 * i / (n - 1))))
        tp.append((0, y + hh * 0.5, z - hh))
    fin(bp, tp, (0.52, 0.72))
    # göğüs yüzgeçleri (iki yan)
    for sgn in (1, -1):
        t = 0.22
        y = -L / 2 + t * L
        w = prof(t) * p["W"] * 0.5
        z = -prof(t) * p["H"] * 0.15
        bp = [(sgn * w * 0.9, y + k * 0.02, z) for k in range(4)]
        tp = [(sgn * (w + 0.06 * L), y + 0.06 * L + k * 0.02, z - 0.03 * L) for k in range(4)]
        fin(bp, tp, (0.74, 0.86) if sgn > 0 else (0.87, 0.99))
    if p.get("adipose"):
        t = 0.8; y = -L / 2 + t * L; z = prof(t) * p["H"] * 0.5
        fin([(0, y, z), (0, y + 0.03, z * 0.95)], [(0, y + 0.02, z + 0.025), (0, y + 0.045, z + 0.02)], (0.27, 0.32))
    me = bpy.data.meshes.new(sp); bm.to_mesh(me); bm.free()
    for poly in me.polygons:
        poly.use_smooth = True
    m = bpy.data.materials.new(sp + "_mat"); m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    img = bpy.data.images.load(tex_path)
    tn = m.node_tree.nodes.new("ShaderNodeTexImage"); tn.image = img
    m.node_tree.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    m.node_tree.links.new(tn.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.35
    m.surface_render_method = 'DITHERED'
    me.materials.append(m)
    o = bpy.data.objects.new(sp, me); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    out = os.path.join(OUT, sp + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
    print("OK", sp, len(me.polygons), "faces ->", out)


def smooth_s(x, a, b):
    t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t)


os.makedirs(OUT, exist_ok=True)
for sp, p in SPECIES.items():
    if ONLY and sp != ONLY:
        continue
    tex = os.path.join(OUT, "_" + sp + "_doku.png")
    Image.fromarray(paint(sp), "RGBA").save(tex)
    build(sp, p, tex)
