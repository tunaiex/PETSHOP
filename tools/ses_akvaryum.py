# Yumuşak akvaryum ortam sesi (dikişsiz döngü): pet shop havası, kulağı yormayan.
#  - çok alçak pompa uğultusu (50/100 Hz)
#  - yavaşça dalgalanan, tizleri kısılmış su şırıltısı (bant geçiren gürültü)
#  - ara ara minik kabarcık "blup"ları (yükselen frekanslı kısa sinüs), seyrek ve kısık
# Çıktı: assets/sesler/akvaryum_huzur.ogg (-27 LUFS civarı)
# Çalıştırma: python3 -I tools/ses_akvaryum.py <proje_kökü>
import sys, os, subprocess, wave
import numpy as np

ROOT = sys.argv[-1]
SR = 32000
DUR = 20.0
N = int(SR * DUR)
rng = np.random.default_rng(7)
t = np.arange(N) / SR


def bandpass(x, lo, hi):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    # yumuşak kenarlı bant (tiz sert olmasın)
    g = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * g, len(x))


# döngüsel olması için tam periyotlu yavaş modülasyonlar
def slow(k, ph):
    return np.sin(2 * np.pi * k * t / DUR + ph)


hum = 0.018 * np.sin(2 * np.pi * 50 * t) + 0.01 * np.sin(2 * np.pi * 100 * t + 0.4)
hum *= 0.85 + 0.15 * slow(3, 0.2)

trickle = bandpass(rng.standard_normal(N), 350, 2600)
trickle /= np.abs(trickle).max()
trickle *= 0.16 * (0.75 + 0.15 * slow(2, 0.0) + 0.1 * slow(7, 1.3))
fine = bandpass(rng.standard_normal(N), 1800, 4200)
fine /= np.abs(fine).max()
fine *= 0.035 * (0.6 + 0.4 * np.clip(slow(5, 2.0), 0, 1))

bub = np.zeros(N)
n_b = int(DUR * 3.2)
for _ in range(n_b):
    s = rng.uniform(0, DUR - 0.12)
    f0 = rng.uniform(500, 1300)
    L = rng.uniform(0.025, 0.06)
    i0 = int(s * SR); n = int(L * SR)
    tt = np.arange(n) / SR
    f = f0 * (1 + 2.5 * tt / L)                     # kabarcık yükselirken frekans artar
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = (1 - np.exp(-tt * 900)) * np.exp(-tt / (L * 0.35))
    bub[i0:i0 + n] += np.sin(ph) * env * rng.uniform(0.04, 0.11)
bub = bandpass(bub, 300, 3500)

x = hum + trickle + fine + bub
# dikişsiz: son 0.6 s başa bindirilerek karıştırılır
xf = int(0.6 * SR)
fade = np.linspace(0, 1, xf)
x[:xf] = x[:xf] * fade + x[-xf:] * (1 - fade)
x = x[:-xf]
x /= np.abs(x).max()
x *= 0.5
pcm = (x * 32767).astype(np.int16)
tmp = os.path.join(ROOT, "tools", "_akv_tmp.wav")
with wave.open(tmp, "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
out = os.path.join(ROOT, "assets/sesler/akvaryum_huzur.ogg")
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-af", "loudnorm=I=-27:TP=-6:LRA=7",
                "-ar", "32000", "-c:a", "libvorbis", "-q:a", "3", out], check=True)
os.remove(tmp)
print("OK", out)
