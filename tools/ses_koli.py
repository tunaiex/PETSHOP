# Koli sesleri (sentez): bant kesme + kapak açılması, ve rafa ürün koyma "tok"u.
# Çıktı: assets/sesler/koli_ac.ogg, assets/sesler/urun_koy.ogg
# Çalıştırma: python3 -I tools/ses_koli.py <proje_kökü>
import sys, os, subprocess, wave, tempfile
import numpy as np

ROOT = sys.argv[-1]
SR = 32000
rng = np.random.default_rng(11)


def bandpass(x, lo, hi):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * g, len(x))


def env(n, a, d):
    t = np.arange(n) / SR
    return np.minimum(1, t / max(a, 1e-4)) * np.exp(-t / d)


def thump(n, f0, d, amp):
    t = np.arange(n) / SR
    body = np.sin(2 * np.pi * f0 * t * (1 - 0.25 * t / (t[-1] + 1e-6))) * np.exp(-t / d)
    air = bandpass(rng.standard_normal(n), 200, 1600) * np.exp(-t / (d * 0.6))
    air /= np.abs(air).max() + 1e-9
    return amp * (0.75 * body + 0.35 * air)


def save(name, x):
    x = x / (np.abs(x).max() + 1e-9) * 0.85
    pcm = (x * 32767).astype(np.int16)
    tmp = tempfile.mktemp(suffix=".wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    out = os.path.join(ROOT, "assets/sesler", name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-af", "loudnorm=I=-20:TP=-3", "-ar", str(SR), "-c:a", "libvorbis", "-q:a", "4", out], check=True)
    os.remove(tmp)
    print(out)


# --- koli_ac: 0.0-0.38 bant yırtılması (çıtırtılı gürültü), 0.45 ve 0.7'de kapak "pof"ları
N = int(SR * 1.15)
x = np.zeros(N)
rip_n = int(SR * 0.38)
rip = bandpass(rng.standard_normal(rip_n), 900, 6500)
crackle = (rng.random(rip_n) < 0.012).astype(float)
crackle = np.convolve(crackle, np.exp(-np.arange(120) / 18.0), mode="same")
rip *= (0.35 + 1.4 * crackle) * env(rip_n, 0.01, 0.5) * np.linspace(0.7, 1.0, rip_n)
x[int(SR * 0.02):int(SR * 0.02) + rip_n] += rip / np.abs(rip).max() * 0.55
for at, f0, amp in [(0.45, 120, 0.9), (0.52, 135, 0.55), (0.72, 110, 0.7), (0.8, 125, 0.45)]:
    n = int(SR * 0.22)
    i = int(SR * at)
    x[i:i + n] += thump(n, f0, 0.035, amp)
# kartonun sürtünme hışırtısı
sw = bandpass(rng.standard_normal(N), 500, 3000) * 0.08
sw *= np.clip(np.sin(np.linspace(0, np.pi, N)) * 1.3, 0, 1)
x += sw
save("koli_ac", x)

# --- urun_koy: kısa yumuşak tok + ince hışırtı
N = int(SR * 0.2)
y = thump(N, 210, 0.018, 1.0)
y += bandpass(rng.standard_normal(N), 1500, 5000) * env(N, 0.001, 0.012) * 0.25
save("urun_koy", y)
