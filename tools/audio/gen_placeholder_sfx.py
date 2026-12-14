# Generates placeholder SFX (self-made, CC0) for FREONIA C-02. Deterministic (seeded).
import math, random, struct, sys, wave, os
SR = 22050
out = sys.argv[1]
os.makedirs(out, exist_ok=True)
def write(name, samples):
    peak = max(1e-6, max(abs(s) for s in samples))
    with wave.open(os.path.join(out, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, s / peak * 0.9)) * 32767)) for s in samples))
def env(i, n, a=0.005, r=None):
    t = i / SR; dur = n / SR
    att = min(1.0, t / a) if a > 0 else 1.0
    return att * math.exp(-t / (r if r else dur / 4))
def lp(sig, k):
    y = 0.0; o = []
    for s in sig: y += k * (s - y); o.append(y)
    return o
rnd = random.Random(7)
def noise(n): return [rnd.uniform(-1, 1) for _ in range(n)]
# punch: low thump + short noise click
n = int(SR * 0.22); nz = lp(noise(n), 0.25)
write('hit_punch.wav', [ (math.sin(2*math.pi*(90 - 40*i/n)*i/SR)*1.0 + nz[i]*0.6*math.exp(-i/(SR*0.02))) * env(i, n, 0.002, 0.06) for i in range(n)])
# sword: metallic partials + bright noise
n = int(SR * 0.45); nz = noise(n)
write('hit_sword.wav', [ (sum(math.sin(2*math.pi*f*i/SR)*a for f, a in [(1180,.5),(1735,.35),(2610,.25),(3920,.15)]) + nz[i]*0.5*math.exp(-i/(SR*0.015))) * env(i, n, 0.001, 0.12) for i in range(n)])
# whoosh: band-swept noise
n = int(SR * 0.3); nz = noise(n); y1 = y2 = 0.0; o = []
for i in range(n):
    k = 0.05 + 0.35 * math.sin(math.pi * i / n)
    y1 += k * (nz[i] - y1); y2 += k * (y1 - y2)
    o.append((y1 - y2) * math.sin(math.pi * i / n) ** 1.5)
write('whoosh.wav', o)
# heavy impact: boom + crack
n = int(SR * 0.6); nz = lp(noise(n), 0.08)
write('impact_heavy.wav', [ (math.sin(2*math.pi*(60 - 25*i/n)*i/SR)*1.0 + nz[i]*1.2) * env(i, n, 0.002, 0.18) for i in range(n)])
# ching (small Thai cymbal feel): two close high partials, long ring
n = int(SR * 1.2)
write('ching.wav', [ (math.sin(2*math.pi*2960*i/SR) + 0.8*math.sin(2*math.pi*3012*i/SR) + 0.3*math.sin(2*math.pi*5130*i/SR)) * env(i, n, 0.001, 0.35) for i in range(n)])
# gong (burst): low partials with slow beating
n = int(SR * 2.0)
write('gong.wav', [ (math.sin(2*math.pi*110*i/SR) + 0.6*math.sin(2*math.pi*113.5*i/SR) + 0.4*math.sin(2*math.pi*247*i/SR) + 0.2*math.sin(2*math.pi*392*i/SR)) * env(i, n, 0.01, 0.7) for i in range(n)])
print('ok')
