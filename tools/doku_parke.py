# Sıcak meşe parke dokusu (döşenebilir): renk, normal ve pürüzlülük haritaları.
# Tahta eni 0,18 m, boyu 1,2 m; doku 2,4 x 2,4 m'yi kaplar (1024 px). numpy + PIL.
#   python3 tools/doku_parke.py assets/textures
import sys, os
import numpy as np
from PIL import Image
out = sys.argv[1]
N = 1024
M = 2.4                       # metre
rng = np.random.default_rng(11)
y, x = np.mgrid[0:N, 0:N] / N * M      # x: tahta boyu yönü, y: en
PW, PL = M / 13, M / 2                  # 13 sıra, her sıra 2 tahta boyu
row = np.floor(y / PW).astype(int)
off = (row * 0.37) % 1.0 * PL
xs = (x + off) % M
col_i = np.floor(xs / PL).astype(int)
plank = row * 7 + col_i
nplank = plank.max() + 1
tone = rng.uniform(-1, 1, nplank)
hue = rng.uniform(-1, 1, nplank)
# Damar: tahta boyunca uzun, hafif dalgalı çizgiler
def noise(scale, seed):
    g = np.random.default_rng(seed).random((int(N / scale) + 2, int(N / scale) + 2))
    gi = np.kron(g, np.ones((scale, scale)))[:N, :N]
    from PIL import ImageFilter
    im = Image.fromarray((gi * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(scale * 0.6))
    return np.asarray(im) / 255.0
n1 = noise(32, 1); n2 = noise(8, 2); n3 = noise(4, 3)
# Boyuna uzamış gürültü: damar çizgileri tahta boyunca akar
def stretched(seed, gx, gy):
    g = np.random.default_rng(seed).random((gy, gx))
    return np.asarray(Image.fromarray((g * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC)) / 255.0
s1 = stretched(4, 6, 120); s2 = stretched(5, 12, 300)
grain = np.sin(y * 520 + s1 * 18 + plank * 2.3) * 0.6 + np.sin(y * 1500 + s2 * 25) * 0.4
grain = 0.5 + 0.5 * grain
knots = np.zeros((N, N))
for k in range(9):
    cx, cy = rng.uniform(0, M), rng.uniform(0, M)
    d = np.sqrt(((x - cx) * 0.6) ** 2 + (y - cy) ** 2)
    knots += np.exp(-(d / 0.025) ** 2) * rng.uniform(0.4, 1.0)
base = np.array([0.78, 0.58, 0.38])
c = base[None, None, :] * (0.88 + 0.12 * tone[plank])[..., None]
c = c * np.stack([1 + 0.04 * hue[plank], np.ones_like(tone[plank]), 1 - 0.05 * hue[plank]], -1)
c *= (0.9 + 0.1 * grain)[..., None]
c *= (0.94 + 0.08 * n2)[..., None]
c *= (1 - 0.25 * np.clip(knots, 0, 1))[..., None]
# Derz: tahta kenarları koyu, ince
ey = np.minimum(y % PW, PW - y % PW) / PW
ex = np.minimum(xs % PL, PL - xs % PL) / PL
seam = np.clip(1 - np.minimum(ey / 0.035, ex / 0.006), 0, 1)
c *= (1 - 0.55 * seam)[..., None]
Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(os.path.join(out, "parke_color.jpg"), quality=92)
# Normal: derzler içe, damar hafif kabartı
h = 0.55 * grain * 0.15 + n3 * 0.05 - seam * 0.9
gy, gx = np.gradient(h)
nrm = np.dstack([-gx * 6, -gy * 6, np.ones_like(h)])
nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
Image.fromarray(((nrm * 0.5 + 0.5) * 255).astype(np.uint8)).save(os.path.join(out, "parke_normal.png"))
# Pürüzlülük: cilalı yüzey (0,35) + damar ve derz
rgh = 0.32 + 0.12 * grain + 0.35 * seam + 0.08 * n2
Image.fromarray((np.clip(rgh, 0, 1) * 255).astype(np.uint8)).save(os.path.join(out, "parke_rough.jpg"), quality=92)
print("OK parke")
