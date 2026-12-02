# Gerçek akvaryum bitkileri (tatlı su):
#   vallisneria_1..3   uzun şerit yapraklı, hafif sarmal, tepede kıvrılan öbekler (Vallisneria spiralis)
#   amazon_kilici_1..2 sapları olan mızrak yapraklı rozet, kenara paralel kavisli damarlar (Echinodorus bleheri)
#   kirmizi_kilic      geniş, kırmızı-kahve benekli rozet (Echinodorus 'Ozelot Red')
#   anubias            yatay rizomdan çıkan koyu yeşil, parlak, oval yapraklar (Anubias barteri)
#   cava_egrelti       rizomdan çıkan uzun mızrak, kabarık dokulu yapraklar (Microsorum pteropus)
# Doku PIL ile boyanır: yaprak boyu v (0 dip, 1 uç), u kenardan kenara (0..1) normalize.
# Köşe rengi: R = yaprağın rastgele fazı, G = yaprak boyunca esneklik (dipte 0, uçta 1);
# oyundaki plant_tex.gdshader bununla akıntıda sallar.
# Çalıştırma: python3 -I tools/blender/akvaryum_bitkileri.py <proje_kökü>
import bpy, bmesh, math, sys, os, random
import numpy as np
from mathutils import Vector, Matrix
from PIL import Image, ImageFilter
ROOT = sys.argv[-1]
OUT = os.path.join(ROOT, "assets/models/decor")
TMP = os.path.join(ROOT, "tools/blender/_cache/bitki")
os.makedirs(TMP, exist_ok=True)


# ---------------------------------------------------------------- dokular
def _noise(h, w, scale, seed):
    rng = np.random.default_rng(seed)
    small = rng.random((max(2, h // scale), max(2, w // scale)))
    im = Image.fromarray((small * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(im, np.float32) / 255.0


def leaf_texture(name, W, H, base, tip, kind, seed=1):
    """kind: 'ribbon' (paralel damar), 'sword' (kavisli boyuna damar), 'ovate' (tüysü yan damar), 'fern'"""
    y = np.linspace(1, 0, H)[:, None].repeat(W, 1)          # t: 0 dip .. 1 uç
    x = np.linspace(-1, 1, W)[None, :].repeat(H, 0)          # kenardan kenara
    ax = np.abs(x)
    b = np.array(base, np.float32)[None, None, :] / 255.0
    tp = np.array(tip, np.float32)[None, None, :] / 255.0
    g = np.clip(y * 0.9 + 0.1, 0, 1)[..., None]
    col = b * (1 - g) + tp * g
    n1 = _noise(H, W, 24, seed)[..., None]; n2 = _noise(H, W, 6, seed + 1)[..., None]
    col *= 0.86 + 0.2 * n1 + 0.06 * n2
    vein = np.zeros((H, W), np.float32)
    def line(d, wdt):
        return np.clip(1.0 - d / wdt, 0, 1)
    if kind == "ribbon":
        for p in (-0.66, -0.33, 0.0, 0.33, 0.66):
            vein = np.maximum(vein, line(np.abs(x - p), 0.06) * (0.9 if p == 0 else 0.55))
        ladder = line(np.abs(((y * 160 + x * 0.3) % 1.0) - 0.5), 0.05) * 0.25
        vein = np.maximum(vein, ladder)
    elif kind == "sword":
        vein = np.maximum(vein, line(ax, 0.045) * 1.0)
        for p in (0.4, 0.74):
            vein = np.maximum(vein, line(np.abs(ax - p), 0.035) * 0.55 * (1 - y ** 6))
        cross = line(np.abs(((y * 38 - ax * 2.2) % 1.0) - 0.5), 0.07) * 0.28 * (ax > 0.05)
        vein = np.maximum(vein, cross)
    elif kind in ("ovate", "fern"):
        vein = np.maximum(vein, line(ax, 0.05) * 1.0)
        freq = 9 if kind == "ovate" else 14
        side = line(np.abs(((y * freq - ax ** 1.3 * 1.6) % 1.0) - 0.5), 0.05) * 0.6 * (ax > 0.05) * (1 - ax ** 4)
        vein = np.maximum(vein, side)
    lighten = 0.16 if kind != "ovate" else 0.1
    col = col * (1 + vein[..., None] * lighten * 2.2)
    # kenar: hafif koyu ve saydamca
    col *= (1 - 0.12 * np.clip((ax - 0.86) / 0.14, 0, 1))[..., None]
    if kind == "fern":     # kabarık doku: hücre benekleri
        cells = _noise(H, W, 3, seed + 7)
        col *= (0.9 + 0.18 * cells)[..., None]
    alpha = np.ones((H, W), np.float32)
    rng = random.Random(seed)
    img = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).convert("RGBA")
    a = Image.fromarray((alpha * 255).astype(np.uint8))
    # yaşlanma lekeleri / benekler
    from PIL import ImageDraw
    d = ImageDraw.Draw(img)
    spots = {"ribbon": 10, "sword": 8, "ovate": 3, "fern": 6}[kind]
    for _ in range(spots):
        cx, cy, r = rng.randint(0, W), rng.randint(0, int(H * 0.5)), rng.randint(2, max(3, W // 40))
        d.ellipse((cx - r, cy - r * 2, cx + r, cy + r * 2), fill=(105, 80, 40, 255))
    if name.startswith("kirmizi"):
        for _ in range(90):
            cx, cy, r = rng.randint(0, W), rng.randint(0, H), rng.randint(W // 40, W // 18)
            d.ellipse((cx - r, cy - r * 1.6, cx + r, cy + r * 1.6), fill=(70, 18, 14, 255))
    # sol alt köşe: rizom / kök rengi (kahverengi)
    d.rectangle((0, int(H * 0.94), int(W * 0.08), H), fill=(78, 56, 34, 255))
    img = img.filter(ImageFilter.GaussianBlur(0.8))
    img.putalpha(a)
    p = os.path.join(TMP, name + ".png")
    img.save(p)
    return p


# ---------------------------------------------------------------- geometri
class Builder:
    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UV")
        self.col = self.bm.loops.layers.float_color.new("Col")

    def quad_grid(self, rows, uvs, cols_rgb):
        """rows: [[Vector]*C]*R; uvs/cols aynı biçimde"""
        R, C = len(rows), len(rows[0])
        vs = [[self.bm.verts.new(p) for p in r] for r in rows]
        for i in range(R - 1):
            for j in range(C - 1):
                f = self.bm.faces.new((vs[i][j], vs[i][j + 1], vs[i + 1][j + 1], vs[i + 1][j]))
                for lp, (a, b) in zip(f.loops, [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]):
                    lp[self.uv].uv = uvs[a][b]
                    lp[self.col] = cols_rgb[a][b]

    def tube(self, pts, radius, uvv, phase, flex0, flex1, sides=5, uc=0.5):
        rows, uvs, cs = [], [], []
        for k, p in enumerate(pts):
            t = k / (len(pts) - 1)
            d = (pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]).normalized()
            s = d.cross(Vector((0, 0, 1)))
            if s.length < 1e-4:
                s = d.cross(Vector((1, 0, 0)))
            s.normalize(); u = d.cross(s)
            r = radius * (1 - 0.3 * t)
            rows.append([p + (s * math.cos(a) + u * math.sin(a)) * r for a in [i / sides * math.tau for i in range(sides + 1)]])
            uvs.append([(uc + 0.02 * (i / sides - 0.5), uvv[0] + (uvv[1] - uvv[0]) * t) for i in range(sides + 1)])
            fl = flex0 + (flex1 - flex0) * t
            cs.append([(phase, fl, 0, 1)] * (sides + 1))
        self.quad_grid(rows, uvs, cs)

    def leaf(self, base, yaw, tilt, length, width, profile, arch=0.6, twist=0.0, fold=0.12, wave=0.0,
             petiole=0.0, segs=14, cols=5, phase=0.0, flex_base=0.0, droop_top=0.0):
        """Taban noktasından çıkan yaprak (isteğe bağlı sap). tilt: dikeyden açı, arch: uca doğru eğilme."""
        d = Vector((math.cos(yaw) * math.sin(tilt), math.sin(yaw) * math.sin(tilt), math.cos(tilt))).normalized()
        outward = Vector((math.cos(yaw), math.sin(yaw), 0))
        total = petiole + length
        p = Vector(base)
        if petiole > 0:
            pts = [p.copy()]
            n = 4
            for k in range(n):
                p = p + d * (petiole / n)
                d = (d + outward * 0.04).normalized()
                pts.append(p.copy())
            self.tube(pts, max(width * 0.07, 0.0009), (0.0, 0.04), phase, flex_base, flex_base + (1 - flex_base) * petiole / total)
        rows, uvs, cs = [], [], []
        step = length / segs
        for k in range(segs + 1):
            t = k / segs
            side = outward.cross(Vector((0, 0, 1))) * -1
            side = side.normalized()
            # yaprak düzlemi: yan vektör, büküm ile döner
            rot = Matrix.Rotation(twist * t, 3, d)
            sv = (rot @ side).normalized()
            nv = d.cross(sv).normalized()
            w = width * profile(t) * 0.5
            row, uvr, cr = [], [], []
            for j in range(cols):
                a = -1 + 2 * j / (cols - 1)
                off = sv * (a * w) + nv * (abs(a) ** 2 * w * fold + wave * w * abs(a) ** 2 * math.sin(t * 23 + phase * 6))
                row.append(p + off)
                uvr.append((0.5 + 0.5 * a, t))
                fl = flex_base + (1 - flex_base) * (petiole + t * length) / total
                cr.append((phase, fl, 0, 1))
            rows.append(row); uvs.append(uvr); cs.append(cr)
            # ilerle: yerçekimi/eğilme, tepede sarkma
            bend = arch * (0.4 + t) / segs + (droop_top * 3.0 / segs if t > 0.7 else 0)
            down = Vector((0, 0, -1))
            d = (d + (down + outward * 0.6) * bend).normalized()
            p = p + d * step
        self.quad_grid(rows, uvs, cs)

    def finish(self, name, tex_path, rough=0.5):
        me = bpy.data.meshes.new(name)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.to_mesh(me); self.bm.free()
        for poly in me.polygons:
            poly.use_smooth = True
        me.color_attributes.active_color = me.color_attributes["Col"]
        m = bpy.data.materials.new(name); m.use_nodes = True
        bs = m.node_tree.nodes["Principled BSDF"]
        t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(tex_path)
        m.node_tree.links.new(t.outputs["Color"], bs.inputs["Base Color"])
        bs.inputs["Roughness"].default_value = rough
        me.materials.append(m)
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        return o


def export(o, name):
    for x in bpy.context.scene.objects:
        x.select_set(x == o)
    bpy.context.view_layer.objects.active = o
    kw = dict(filepath=os.path.join(OUT, name + ".glb"), export_format='GLB', use_selection=True, export_yup=True)
    try:
        bpy.ops.export_scene.gltf(**kw, export_vertex_color='ACTIVE')
    except TypeError:
        bpy.ops.export_scene.gltf(**kw, export_colors=True)
    print("OK", name, len(o.data.polygons), "yüz")


def prof_ribbon(t):
    return 1.0 - max(0.0, (t - 0.82) / 0.18) ** 1.6


def prof_sword(t):
    return math.sin(math.pi * min(1.0, t * 0.97 + 0.03)) ** 0.75 * (1 - 0.15 * t)


def prof_ovate(t):
    # yumurta biçimi, sivri uç
    return math.sin(math.pi * min(1.0, 0.08 + t * 0.92)) ** 0.7 * (1.0 - 0.45 * t ** 1.6)


def prof_lance(t):
    return math.sin(math.pi * min(1.0, 0.04 + t * 0.96)) ** 0.9


def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ---------------------------------------------------------------- bitkiler
def vallisneria(idx):
    fresh(); rnd = random.Random(10 + idx)
    tex = leaf_texture("vallisneria", 128, 1024, (52, 96, 30), (118, 160, 58), "ribbon", seed=idx)
    b = Builder()
    clusters = [(0, 0)] + [(rnd.uniform(-0.035, 0.035), rnd.uniform(-0.03, 0.03)) for _ in range(rnd.randint(1, 2))]
    for (cx, cy) in clusters:
        for k in range(rnd.randint(7, 10)):
            L = 0.40 * rnd.uniform(0.55, 1.0)
            b.leaf((cx + rnd.uniform(-0.006, 0.006), cy + rnd.uniform(-0.006, 0.006), 0), rnd.uniform(0, math.tau),
                   math.radians(rnd.uniform(3, 18)), L, rnd.uniform(0.006, 0.009), prof_ribbon,
                   arch=rnd.uniform(0.05, 0.18), twist=rnd.uniform(2.0, 5.0) * rnd.choice([-1, 1]), fold=0.05,
                   segs=18, cols=3, phase=rnd.random(), droop_top=rnd.uniform(0.0, 0.25))
    export(b.finish("vallisneria_%d" % idx, tex, 0.45), "vallisneria_%d" % idx)


def sword(name, seed, red=False):
    fresh(); rnd = random.Random(seed)
    if red:
        tex = leaf_texture(name, 256, 1024, (95, 38, 26), (168, 70, 44), "sword", seed=seed)
    else:
        tex = leaf_texture(name, 256, 1024, (38, 92, 30), (96, 156, 48), "sword", seed=seed)
    b = Builder()
    n = rnd.randint(10, 12) if red else rnd.randint(14, 18)
    for k in range(n):
        inner = k / n
        yaw = k * 2.39996 + rnd.uniform(-0.2, 0.2)
        tilt = math.radians(12 + 50 * (1 - inner) + rnd.uniform(-6, 6))
        L = (0.14 if not red else 0.12) * rnd.uniform(0.7, 1.0) * (0.75 + 0.35 * inner)
        Wd = L * (0.2 if not red else 0.3)
        b.leaf((rnd.uniform(-0.004, 0.004), rnd.uniform(-0.004, 0.004), 0), yaw, tilt, L, Wd, prof_sword,
               arch=rnd.uniform(0.6, 1.1), twist=rnd.uniform(-0.4, 0.4), fold=0.16, wave=0.06,
               petiole=L * rnd.uniform(0.35, 0.55), segs=12, cols=5, phase=rnd.random())
    export(b.finish(name, tex, 0.42), name)


def rhizome(b, length, radius, seed):
    rnd = random.Random(seed)
    pts = [Vector((-length / 2 + length * k / 6, rnd.uniform(-0.003, 0.003), radius + 0.002 * math.sin(k))) for k in range(7)]
    b.tube(pts, radius, (0.01, 0.04), 0.0, 0.0, 0.0, sides=7, uc=0.035)
    return pts


def anubias():
    fresh(); rnd = random.Random(77)
    tex = leaf_texture("anubias", 256, 512, (20, 62, 22), (34, 88, 32), "ovate", seed=77)
    b = Builder()
    pts = rhizome(b, 0.08, 0.006, 77)
    for k in range(11):
        base = pts[1 + k % 5] + Vector((0, 0, 0.004))
        yaw = rnd.uniform(0, math.tau)
        L = rnd.uniform(0.055, 0.085)
        b.leaf(base, yaw, math.radians(rnd.uniform(20, 55)), L, L * 0.5, prof_ovate, arch=0.45,
               fold=0.14, petiole=rnd.uniform(0.012, 0.03), segs=10, cols=5, phase=rnd.random(), flex_base=0.0)
    export(b.finish("anubias", tex, 0.25), "anubias")


def java_fern():
    fresh(); rnd = random.Random(91)
    tex = leaf_texture("cava_egrelti", 192, 1024, (30, 72, 28), (70, 120, 42), "fern", seed=91)
    b = Builder()
    pts = rhizome(b, 0.07, 0.004, 91)
    for k in range(12):
        base = pts[1 + k % 5] + Vector((0, 0, 0.003))
        L = rnd.uniform(0.11, 0.18)
        b.leaf(base, rnd.uniform(0, math.tau), math.radians(rnd.uniform(6, 32)), L, L * 0.17, prof_lance,
               arch=rnd.uniform(0.35, 0.75), twist=rnd.uniform(-0.6, 0.6), fold=0.12, wave=0.1,
               petiole=0.01, segs=14, cols=5, phase=rnd.random())
    export(b.finish("cava_egrelti", tex, 0.4), "cava_egrelti")


for i in (1, 2, 3):
    vallisneria(i)
sword("amazon_kilici_1", 21)
sword("amazon_kilici_2", 22)
sword("kirmizi_kilic", 31, red=True)
anubias()
java_fern()
