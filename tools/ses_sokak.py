# Sokak sesleri (sentez): araba kornası (iki tonlu kısa "düt"), güvercin kanat çırpışı.
# Çıktı: assets/sesler/korna.ogg, assets/sesler/kanat.ogg
# Çalıştırma: python3 -I tools/ses_sokak.py <proje_kökü>
import sys, os, subprocess, wave, tempfile
import numpy as np

ROOT = sys.argv[-1]
SR = 32000
rng = np.random.default_rng(3)


def bandpass(x, lo, hi):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * g, len(x))


def save(name, x, lufs=-20):
    x = x / (np.abs(x).max() + 1e-9) * 0.85
    pcm = (x * 32767).astype(np.int16)
    tmp = tempfile.mktemp(suffix=".wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    out = os.path.join(ROOT, "assets/sesler", name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-af", "loudnorm=I=%d:TP=-3" % lufs, "-ar", str(SR), "-c:a", "libvorbis", "-q:a", "4", out], check=True)
    os.remove(tmp)
    print(out)


def horn(dur):
    n = int(SR * dur)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for f0 in (415.0, 495.0):   # iki borulu korna, hafif uyumsuz
        ph = 2 * np.pi * f0 * t + 0.4 * np.sin(2 * np.pi * 5.0 * t)
        sq = np.tanh(3.2 * np.sin(ph))
        x += sq
    x = bandpass(x, 300, 3200)
    env = np.minimum(1, t / 0.012) * np.minimum(1, (dur - t) / 0.04)
    return x * env


# korna: kısa iki "düt düt"
a = horn(0.16)
b = horn(0.3)
gap = np.zeros(int(SR * 0.09))
save("korna", np.concatenate([a, gap, b, np.zeros(int(SR * 0.1))]), -18)

# kanat: 8-10 hızlı "fır" (gürültü darbeleri), giderek seyrekleşir
N = int(SR * 1.1)
x = np.zeros(N)
at = 0.0
k = 0
while at < 0.95:
    n = int(SR * 0.05)
    i = int(SR * at)
    burst = bandpass(rng.standard_normal(n), 400, 4000) * np.hanning(n)
    x[i:i + n] += burst * (1.0 - at * 0.6)
    at += 0.075 + k * 0.006
    k += 1
save("kanat", x, -22)
