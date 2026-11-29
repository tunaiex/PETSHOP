import subprocess, re, sys
src, prefix, n = sys.argv[1], sys.argv[2], int(sys.argv[3])
def segs(noise, dur):
    out = subprocess.run(["ffmpeg", "-i", src, "-af", f"silencedetect=noise={noise}dB:d={dur}", "-f", "null", "-"], capture_output=True, text=True).stderr
    st = [float(x) for x in re.findall(r"silence_start: ([\d.]+)", out)]
    en = [float(x) for x in re.findall(r"silence_end: ([\d.]+)", out)]
    total = float(re.search(r"Duration: (\d+):(\d+):([\d.]+)", out).groups()[2]) + 60 * float(re.search(r"Duration: (\d+):(\d+):([\d.]+)", out).groups()[1])
    # konuşma parçaları: sessizlik bitişinden sonraki sessizlik başlangıcına
    pts = []
    cur = 0.0
    for s, e in zip(st, en + [total] * (len(st) - len(en))):
        if s - cur > 0.15:
            pts.append((cur, s))
        cur = e
    if total - cur > 0.15:
        pts.append((cur, total))
    return pts
best = None
for noise in (-40, -35, -45, -30):
    for dur in (0.7, 0.9, 0.6, 1.1, 0.5):
        p = segs(noise, dur)
        if len(p) == n:
            best = p; break
    if best: break
if not best:
    print("BULUNAMADI", [len(segs(-40, d)) for d in (0.5, 0.7, 0.9, 1.1)]); sys.exit(1)
for i, (a, b) in enumerate(best):
    a = max(0, a - 0.08); b = b + 0.12
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", src, "-ss", f"{a:.3f}", "-to", f"{b:.3f}", "-ac", "1", "-c:a", "libvorbis", "-q:a", "4", f"{prefix}_{i+1:02d}.ogg"])
print("OK", len(best), [round(b - a, 2) for a, b in best])
