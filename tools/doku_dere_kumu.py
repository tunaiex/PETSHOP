# Akvaryum "dere kumu" zemini (kullanıcının Akvaryum.blend tasarımından): kuvars kum, dalgalı
# yüzey, serpiştirilmiş renkli çakıllar. Renkler .blend'deki rampalardan alındı.
# Döşenebilir (FFT ile periyodik gürültü). Çıktı: dere_kumu_color.jpg, _normal.png, _rough.jpg
#   python3 tools/doku_dere_kumu.py assets/textures/aquarium
import sys, os
import numpy as np
from PIL import Image
out = sys.argv[1]
N = 1024
rng = np.random.default_rng(21)

def pnoise(beta, seed):
    """Periyodik (döşenebilir) 1/f^beta gürültü, 0..1"""
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(N)
    fx, fy = np.meshgrid(f, f)
    k = np.sqrt(fx ** 2 + fy ** 2); k[0, 0] = 1
    spec = (r.normal(size=(N, N)) + 1j * r.normal(size=(N, N))) / k ** beta
    spec[0, 0] = 0
    n = np.real(np.fft.ifft2(spec))
    return (n - n.min()) / (n.max() - n.min())

def ramp(x, stops):
    xs = [s[0] for s in stops]; cs = np.array([s[1] for s in stops])
    return np.stack([np.interp(x, xs, cs[:, i]) for i in range(3)], -1)

big = pnoise(1.8, 1); mid = pnoise(1.2, 2); fine = pnoise(0.4, 3)
# Kum rampası (Dere kumu • kuvars ve tortu), biraz açılmış: akvaryumda açık kum
sand_stops = [(0.23, (0.30, 0.22, 0.12)), (0.54, (0.62, 0.50, 0.33)), (0.76, (0.86, 0.78, 0.60)), (1.0, (0.92, 0.86, 0.72))]
v = 0.62 + 0.25 * mid + 0.13 * fine
col = ramp(np.clip(v, 0, 1), sand_stops)
# Dalga izleri (kum çizgileri)
yy, xx = np.mgrid[0:N, 0:N] / N
ripple = 0.5 + 0.5 * np.sin((xx * 9 + big * 2.5) * 2 * np.pi)
height = big * 0.6 + ripple * 0.12 + fine * 0.08
col *= (0.92 + 0.1 * ripple)[..., None]
# Çakıllar: 4 palet, küçük elipsler
pebble_stops = [
    [(0.0, (0.112, 0.081, 0.045)), (0.5, (0.25, 0.18, 0.1)), (1.0, (0.345, 0.248, 0.138))],
    [(0.0, (0.234, 0.18, 0.104)), (0.5, (0.52, 0.4, 0.23)), (1.0, (0.718, 0.552, 0.317))],
    [(0.0, (0.058, 0.076, 0.047)), (0.5, (0.13, 0.17, 0.105)), (1.0, (0.179, 0.235, 0.145))],
    [(0.0, (0.45, 0.45, 0.42)), (0.5, (0.62, 0.61, 0.57)), (1.0, (0.8, 0.79, 0.75))],
]
pebble_h = np.zeros((N, N))
for i in range(300):
    cx, cy = rng.integers(0, N, 2)
    r = rng.uniform(3, 11)
    a = rng.uniform(0, np.pi)
    e = rng.uniform(0.55, 1.0)
    R = int(r * 1.6) + 2
    ys, xs = np.mgrid[-R:R + 1, -R:R + 1]
    xr = xs * np.cos(a) + ys * np.sin(a); yr = -xs * np.sin(a) + ys * np.cos(a)
    d = (xr / r) ** 2 + (yr / (r * e)) ** 2
    m = np.clip(1 - d, 0, 1)
    if m.max() <= 0:
        continue
    pal = pebble_stops[rng.integers(0, 4)]
    tone = rng.uniform(0.55, 1.0)
    pc = ramp(np.array([tone]), pal)[0]
    iy = (cy + ys) % N; ix = (cx + xs) % N
    mask = m > 0
    shade = (0.75 + 0.35 * np.sqrt(m))[..., None]
    col[iy[mask], ix[mask]] = (pc * shade)[mask]
    pebble_h[iy[mask], ix[mask]] = np.maximum(pebble_h[iy[mask], ix[mask]], np.sqrt(m[mask]) * 0.9)
height = height + pebble_h
# Ambient oklüzyon: çakıl dibi ve çukurlar hafif koyu
col *= (0.88 + 0.12 * np.clip(height / height.max(), 0, 1))[..., None]
Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).save(os.path.join(out, "dere_kumu_color.jpg"), quality=92)
gy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
gx = np.roll(height, -1, 1) - np.roll(height, 1, 1)
nrm = np.dstack([-gx * 18, gy * 18, np.ones((N, N))])
nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
Image.fromarray(((nrm * 0.5 + 0.5) * 255).astype(np.uint8)).save(os.path.join(out, "dere_kumu_normal.png"))
rgh = np.clip(0.82 + 0.1 * fine - 0.35 * pebble_h, 0, 1)
Image.fromarray((rgh * 255).astype(np.uint8)).save(os.path.join(out, "dere_kumu_rough.jpg"), quality=92)
print("OK dere kumu")
