# Dükkân radyosu Kanal 2: sentezlenmiş lo-fi döngü (telifsiz, tamamen kodla üretilir).
# Cmaj7 - Am7 - Dm7 - G7, 75 BPM, 8 ölçü; elektrik piyano, bas, kick/snare/hihat, plak cızırtısı.
# Döngünün sonu başına kusursuz bağlanır. Çıktı: assets/sesler/radyo/kanal2_lofi.wav
import numpy as np, wave, sys, os
SR = 44100
BPM = 75
beat = 60.0 / BPM
bars = 8
dur = bars * 4 * beat
N = int(dur * SR)
t = np.arange(N) / SR
out = np.zeros(N)
rng = np.random.default_rng(3)


def note(f, start, length, amp, kind="ep"):
    i0 = int(start * SR); n = int(length * SR)
    if i0 >= N:
        return
    n = min(n, N - i0)
    tt = np.arange(n) / SR
    if kind == "ep":   # elektrik piyano: temel + 2. harmonik + hafif FM, üstel sönüm
        env = np.exp(-tt * 1.6) * (1 - np.exp(-tt * 200))
        s = np.sin(2 * np.pi * f * tt + 0.8 * np.exp(-tt * 3) * np.sin(2 * np.pi * f * 2 * tt))
        s += 0.25 * np.sin(2 * np.pi * f * 3 * tt) * np.exp(-tt * 4)
    else:              # bas
        env = np.exp(-tt * 2.2) * (1 - np.exp(-tt * 300))
        s = np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * f * 2 * tt)
    out[i0:i0 + n] += s * env * amp


def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12)


chords = [[60, 64, 67, 71], [57, 60, 64, 67], [62, 65, 69, 72], [55, 59, 62, 65]]
roots = [36, 33, 38, 31]
for b in range(bars):
    c = chords[b % 4]
    t0 = b * 4 * beat
    for k, m in enumerate(c):                  # akor hafif arpejli
        note(mtof(m), t0 + k * 0.025, 3.6 * beat, 0.11)
    note(mtof(c[-1] + 12), t0 + 2.5 * beat, 1.2 * beat, 0.05)   # küçük melodi dokunuşu
    note(mtof(roots[b % 4]), t0, 1.8 * beat, 0.28, "bass")
    note(mtof(roots[b % 4] + 7), t0 + 2.5 * beat, 1.2 * beat, 0.2, "bass")


def drum(kind, start, amp):
    i0 = int(start * SR)
    n = int(0.35 * SR)
    n = min(n, N - i0)
    if n <= 0:
        return
    tt = np.arange(n) / SR
    if kind == "kick":
        f = 50 + 70 * np.exp(-tt * 30)
        s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 9)
    elif kind == "snare":
        s = rng.normal(size=n) * np.exp(-tt * 18) * 0.7 + np.sin(2 * np.pi * 190 * tt) * np.exp(-tt * 25) * 0.4
    else:
        nz = rng.normal(size=n)
        nz = nz - np.convolve(nz, np.ones(6) / 6, "same")  # yüksek geçiren
        s = nz * np.exp(-tt * 60)
    out[i0:i0 + n] += s * amp


for b in range(bars):
    t0 = b * 4 * beat
    swing = beat * 0.08
    drum("kick", t0, 0.55); drum("kick", t0 + 2.5 * beat, 0.45)
    drum("snare", t0 + beat, 0.22); drum("snare", t0 + 3 * beat, 0.22)
    for h in range(8):
        drum("hat", t0 + h * beat / 2 + (swing if h % 2 else 0), 0.06 if h % 2 else 0.09)

# sıcak ton: basit alçak geçiren (yumuşak), plak cızırtısı ve hışırtı
k = np.ones(9) / 9
out = np.convolve(out, k, "same")
crackle = np.zeros(N)
idx = rng.integers(0, N, size=int(dur * 9))
crackle[idx] = rng.normal(size=idx.size) * 0.25
out += crackle + rng.normal(size=N) * 0.004
# döngü sınırı: son 50 ms ile ilk 50 ms'yi yumuşat
f = int(0.05 * SR)
ramp = np.linspace(0, 1, f)
out[:f] *= ramp
out[-f:] *= ramp[::-1]
out = out / np.max(np.abs(out)) * 0.8
pcm = (out * 32767).astype(np.int16)
path = os.path.join(sys.argv[1], "assets", "sesler", "radyo", "kanal2_lofi.wav")
with wave.open(path, "w") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
print("tamam", round(dur, 1), "sn")
