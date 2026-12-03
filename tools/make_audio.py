#!/usr/bin/env python3
"""Synthesize tiny retro SFX wavs for Retro Reel."""
import os, math, struct, wave, random
OUT = os.path.join(os.path.dirname(__file__), "..", "assets")
SR = 22050

def write_wav(name, samples):
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        frames = b"".join(struct.pack("<h", max(-32767, min(32767, int(s * 32767)))) for s in samples)
        w.writeframes(frames)
    print("wrote", name)

def tone(dur, f0, f1, vol=0.5, shape="square"):
    n = int(SR * dur); out = []
    for i in range(n):
        t = i / SR; f = f0 + (f1 - f0) * (i / n)
        ph = 2 * math.pi * f * t
        v = math.sin(ph) if shape == "sine" else (1.0 if math.sin(ph) >= 0 else -1.0) * 0.6
        env = 1.0 - (i / n) ** 2
        out.append(v * vol * env)
    return out

def noise(dur, vol=0.3, sweep=False):
    n = int(SR * dur); out = []; last = 0.0
    for i in range(n):
        r = random.uniform(-1, 1)
        k = 0.15 + 0.7 * (i / n) if sweep else 0.4
        last = last + k * (r - last)
        env = math.sin(math.pi * i / n)
        out.append(last * vol * env)
    return out

random.seed(7)
write_wav("jump.wav", tone(0.16, 300, 720, 0.45))
write_wav("rewind.wav", noise(0.5, 0.5, sweep=True) )
write_wav("pause.wav", tone(0.09, 880, 880, 0.4, "sine") + tone(0.07, 660, 660, 0.35, "sine"))
write_wav("hit.wav", tone(0.18, 500, 120, 0.55))
write_wav("checkpoint.wav", tone(0.1, 660, 660, 0.4, "sine") + tone(0.14, 990, 990, 0.4, "sine"))
write_wav("sticker.wav", tone(0.08, 1046, 1046, 0.4, "sine") + tone(0.08, 1318, 1318, 0.4, "sine") + tone(0.16, 1568, 1568, 0.4, "sine"))
write_wav("death.wav", tone(0.35, 600, 60, 0.5) )
win = []
for f in [523, 659, 784, 1046]:
    win += tone(0.14, f, f, 0.42, "sine")
write_wav("win.wav", win)
write_wav("hiss.wav", noise(1.2, 0.10))
print("AUDIO DONE")
