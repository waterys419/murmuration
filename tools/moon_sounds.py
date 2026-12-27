"""Makes every sound of the ringed moon from nothing but sums: the quiet air, glass notes, the hum of
each one you can fly as, a few soft held notes for as long as the moon has no song, and the rest.
Run from the repo:  python3 tools/moon_sounds.py   (needs numpy). Writes game/moon_sounds/*.wav"""
import os, wave
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "moon_sounds")
os.makedirs(OUT, exist_ok=True)
R = 32000
TAU = 2 * np.pi


def save(name, x, peak=0.8, rate=R):
    x = np.asarray(x, dtype=float)
    x = x / max(np.abs(x).max(), 1e-9) * peak
    pcm = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1 if x.ndim == 1 else 2)
        f.setsampwidth(2)
        f.setframerate(rate)
        f.writeframes(pcm.tobytes())
    print(f"{name:10s} {len(x)/rate:6.2f} s  rms {np.sqrt((x**2).mean()):.3f}")


def shaped(n, gain, seed, rate=R):
    """Noise with a given spectrum. It wraps round, so it loops with no seam."""
    r = np.random.default_rng(seed)
    f = np.fft.rfftfreq(n, 1 / rate)
    x = np.fft.irfft(np.fft.rfft(r.standard_normal(n)) * gain(f), n)
    return x / x.std()


def low(hi, order=4):
    return lambda f: 1 / np.sqrt(1 + (f / hi) ** (2 * order)) * (f > 18)


def slow(n, parts, seed):
    r = np.random.default_rng(seed)
    t = np.arange(n) / n
    x = sum(np.sin(TAU * (k * t + r.random())) / k ** 0.7 for k in range(1, parts + 1))
    return (x - x.min()) / (x.max() - x.min())


def whole(freq, seconds):
    """The nearest pitch that fits a whole number of waves into the loop."""
    return round(freq * seconds) / seconds


def air():
    s = 32.0
    n = int(s * R)
    t = np.arange(n) / R
    out = []
    for ch in range(2):
        x = shaped(n, low(120, 2), 5 + ch) * (0.55 + 0.45 * slow(n, 3, 9)) * 0.18
        swell = 0.6 + 0.4 * np.sin(TAU * t * 2 / s + ch * 0.6)
        for f, a in [(55.0, 1.0), (82.41, 0.7), (110.0, 0.22)]:
            f = whole(f, s) + ch / s * (1 if f > 60 else 0)
            x += np.sin(TAU * f * t + ch) * a * 0.10 * swell
        out.append(x)
    save("air", np.stack(out, 1), 0.7)


def held():
    """Four soft notes that come and go, each on its own slow breath. A place holder, not a song."""
    rate = 22050
    s = 64.0
    n = int(s * rate)
    t = np.arange(n) / rate
    out = np.zeros((n, 2))
    for k, (f, a, pan) in enumerate([(73.42, 1.0, 0.0), (110.0, 0.8, -0.35), (185.0, 0.5, 0.4), (329.63, 0.28, -0.15)]):
        env = (0.5 - 0.5 * np.cos(TAU * (t / 16.0 + k * 0.29))) ** 1.3
        env *= 0.72 + 0.28 * np.sin(TAU * t / s * (k + 1) + k)
        for ch in range(2):
            x = 0
            for d in (-1, 1):
                ff = whole(f, s) + d * round(f * 0.0016 * s) / s
                ph = TAU * ff * t + d + ch * 0.7
                x = x + np.sin(ph) + 0.11 * np.sin(3 * ph) / 1.0 + 0.10 * np.sin(2 * ph)
            out[:, ch] += x * env * a * (1 + pan * (1 if ch else -1)) * 0.5
    save("held", out, 0.6, rate)


def bell():
    """One glass note, 740 Hz. The game plays it higher and lower."""
    t = np.arange(int(4.6 * R)) / R
    f = 739.99
    x = np.sin(TAU * f * t) * np.exp(-t * 1.05)
    x += 0.34 * np.sin(TAU * f * 2.756 * t + 0.4) * np.exp(-t * 2.4)
    x += 0.10 * np.sin(TAU * f * 5.404 * t + 1.1) * np.exp(-t * 5.0)
    x += 0.10 * np.sin(TAU * f * 1.0016 * t) * np.exp(-t * 0.8)
    x *= np.minimum(t / 0.006, 1) * np.clip((4.6 - t) / 0.5, 0, 1)
    save("bell", x, 0.7)


def glass():
    t = np.arange(int(5.0 * R)) / R
    f = 1479.98
    env = np.minimum(t / 0.025, 1) * np.exp(-t * 0.95)
    x = np.sin(TAU * f * t) + 0.32 * np.sin(TAU * f * 2.756 * t) * np.exp(-t * 1.4) + 0.14 * np.sin(TAU * f * 5.404 * t) * np.exp(-t * 2.4)
    save("glass", x * env * np.clip((5.0 - t) / 0.6, 0, 1), 0.6)


def chord():
    t = np.arange(int(5.0 * R)) / R
    x = 0
    for k, f in enumerate([587.33, 880.0, 1174.66]):
        u = np.maximum(t - 0.09 * k, 0)
        e = np.minimum(u / 0.05, 1) * np.exp(-u * 0.95)
        x = x + (np.sin(TAU * f * u) + 0.18 * np.sin(TAU * 2 * f * u) * np.exp(-u * 2) + 0.12 * np.sin(TAU * f * 0.5 * u)) * e / (1 + 0.3 * k)
    save("chord", x * np.clip((5.0 - t) / 0.6, 0, 1), 0.7)


def hums():
    s = 12.0
    n = int(s * R)
    t = np.arange(n) / R
    # the star: two clear tones that shimmer against each other
    x = 0
    for f, a in [(440.0, 1.0), (659.25, 0.7), (880.0, 0.22), (1318.5, 0.12)]:
        g = whole(f, s)
        x = x + a * np.sin(TAU * g * t) * (0.65 + 0.35 * np.sin(TAU * t * round(3 + a * 5) / s + f))
    save("hum_star", x, 0.5)
    # the asteroid: deep stone, and a little gravel moving
    x = np.sin(TAU * whole(68, s) * t) + 0.35 * np.sin(TAU * whole(102, s) * t + 1) * slow(n, 4, 3)
    x += 0.30 * np.sin(TAU * whole(34, s) * t)
    grit = shaped(n, lambda f: (f > 60) * 1 / (1 + (f / 420) ** 3), 8) * slow(n, 24, 4) ** 3
    save("hum_stone", x * (0.8 + 0.2 * slow(n, 3, 6)) + grit * 0.42, 0.7)
    # moving through nothing: a soft flow, for the rest
    x = shaped(n, lambda f: (f > 30) / np.sqrt(np.maximum(f, 30)) / (1 + (f / 140) ** 3), 12) * (0.7 + 0.3 * slow(n, 4, 13))
    save("hum_flow", x, 0.6)


def knocks():
    for k in range(3):
        r = np.random.default_rng(40 + k)
        t = np.arange(int(1.5 * R)) / R
        f = 52 + 34 * np.exp(-t * 16) + k * 3
        x = np.sin(TAU * np.cumsum(f) / R) * np.exp(-t * 9)
        x += shaped(len(t), low(300, 2), 50 + k) * np.exp(-t * 26) * 0.22
        # small bits of ice ringing as they part
        for i in range(5):
            at = 0.015 + r.random() * 0.22
            g = 1174.66 * r.choice([1, 1.335, 1.498, 2.0, 2.24])
            u = np.maximum(t - at, 0)
            x += 0.09 * np.sin(TAU * g * u) * np.exp(-u * 11) * np.minimum(u / 0.002, 1)
        save(f"knock_{k}", x * np.clip((1.5 - t) / 0.2, 0, 1), 0.8)
    t = np.arange(int(1.9 * R)) / R
    x = shaped(len(t), low(260, 2), 61) * np.sin(np.pi * np.clip(t / 1.9, 0, 1)) ** 1.6
    save("shove", x + 0.7 * np.sin(TAU * 62 * t) * np.sin(np.pi * t / 1.9) ** 2, 0.6)


def deep():
    """两声低沉、温柔、悠长的呼唤：缓缓上滑，再落回。"""
    for k, (a, b, c, s) in enumerate([(98.0, 146.83, 110.0, 5.6), (82.41, 123.47, 92.5, 6.4)]):
        n = int((s + 2.4) * R)
        t = np.arange(n) / R
        u = np.clip(t / s, 0, 1)
        up = np.clip(u / 0.46, 0, 1)
        up = up * up * (3 - 2 * up)
        dn = np.clip((u - 0.52) / 0.48, 0, 1)
        dn = dn * dn * (3 - 2 * dn)
        f = a * (b / a) ** up * (c / b) ** dn
        f *= 1 + 0.012 * np.sin(TAU * 0.18 * t * 9 * np.clip(u, 0.2, 1)) * np.sin(np.pi * u) ** 2
        ph = TAU * np.cumsum(f) / R
        env = np.sin(np.pi * u) ** 0.8 * (t < s)
        x = (0.62 * np.sin(ph) + 0.26 * np.sin(2 * ph + 0.4) + 0.10 * np.sin(3 * ph + 1.0) + 0.05 * np.sin(4 * ph)) * env
        # 远处的回响：左右略有先后
        out = []
        for ch in range(2):
            y = x.copy()
            for d, g in [(0.31, 0.42), (0.57, 0.33), (0.93, 0.24), (1.37, 0.16), (1.9, 0.10)]:
                q = int((d + 0.013 * ch) * R)
                y[q:] += x[:-q] * g
            spec = np.fft.rfft(y)
            y = np.fft.irfft(spec * low(520, 3)(np.fft.rfftfreq(n, 1 / R)), n)
            out.append(y * np.clip((s + 2.4 - t) / 0.8, 0, 1))
        save(f"deep_{k}", np.stack(out, 1), 0.7)


def pluck():
    """A small metal tongue, plucked: what the loose rocks sing with. 587.33 Hz."""
    t = np.arange(int(2.6 * R)) / R
    f = 587.33
    x = np.sin(TAU * f * t) * np.exp(-t * 2.6) + 0.42 * np.sin(TAU * f * 2 * t + 0.3) * np.exp(-t * 5.5)
    x += 0.22 * np.sin(TAU * f * 5.42 * t) * np.exp(-t * 16) + 0.10 * np.sin(TAU * f * 0.5 * t) * np.exp(-t * 3)
    x += 0.06 * shaped(len(t), lambda g: (g > 1500) * (g < 7000), 71) * np.exp(-t * 90)
    save("pluck", x * np.minimum(t / 0.002, 1) * np.clip((2.6 - t) / 0.4, 0, 1), 0.7)


def tok():
    """A wooden bar, tapped: touching something. 587.33 Hz."""
    t = np.arange(int(0.9 * R)) / R
    f = 587.33
    x = np.sin(TAU * f * t) * np.exp(-t * 8) + 0.30 * np.sin(TAU * f * 3.93 * t) * np.exp(-t * 26) + 0.10 * np.sin(TAU * f * 9.2 * t) * np.exp(-t * 60)
    save("tok", x * np.minimum(t / 0.0015, 1) * np.clip((0.9 - t) / 0.2, 0, 1), 0.7)


def drop():
    """A drop into still water, for the thin veil of dust: it lands and slides up to its note, 783.99 Hz."""
    t = np.arange(int(1.6 * R)) / R
    f = 783.99 * (1 - 0.42 * np.exp(-t / 0.028))
    ph = TAU * np.cumsum(f) / R
    x = np.sin(ph) * np.exp(-t * 4.2) + 0.25 * np.sin(2 * ph) * np.exp(-t * 9)
    save("drop", x * np.minimum(t / 0.004, 1) * np.clip((1.6 - t) / 0.3, 0, 1), 0.6)


def swish():
    """Slipping past something: a breath of air that rises and is gone. Three of them."""
    for k in range(3):
        n = int(0.75 * R)
        t = np.arange(n) / R
        u = t / 0.75
        x = 0
        for q in range(4):  # a few narrow bands, one after the other, make it sweep
            mid = 420 * (1.0 + 0.12 * k) * 1.5 ** q
            x = x + shaped(n, lambda g, m=mid: np.exp(-((g - m) / (m * 0.22)) ** 2), 80 + k * 7 + q) * np.exp(-((u - 0.24 - 0.13 * q) / 0.17) ** 2) / (1 + 0.5 * q)
        save(f"swish_{k}", x * np.sin(np.pi * u) ** 0.8, 0.5)


def shimmer():
    """A handful of tiny bells let fall together, all from the same five notes."""
    n = int(3.4 * R)
    t = np.arange(n) / R
    r = np.random.default_rng(91)
    out = np.zeros((n, 2))
    for k in range(22):
        f = r.choice([1174.66, 1318.51, 1567.98, 1760.0, 1975.53, 2349.32, 2637.02])
        u = np.maximum(t - 0.05 * k * r.uniform(0.7, 1.2), 0)
        y = (np.sin(TAU * f * u) + 0.2 * np.sin(TAU * f * 2.756 * u) * np.exp(-u * 4)) * np.exp(-u * 3.0) * np.minimum(u / 0.004, 1) * r.uniform(0.3, 1.0) / (1 + 0.04 * k)
        pan = r.uniform(0.2, 0.8)
        out[:, 0] += y * (1 - pan)
        out[:, 1] += y * pan
    save("shimmer", out * np.clip((3.4 - t) / 0.6, 0, 1)[:, None], 0.6)


def ship():
    """The bell of an old ship, far away and half asleep. 293.66 Hz."""
    t = np.arange(int(5.5 * R)) / R
    f = 293.66
    x = 0
    for k, a, d in [(0.5, 0.35, 0.5), (1.0, 1.0, 0.7), (2.0, 0.5, 1.1), (3.0, 0.35, 1.7), (4.02, 0.18, 2.6), (6.01, 0.08, 4.0)]:
        x = x + a * np.sin(TAU * f * k * t + k) * np.exp(-t * d) * (1 + 0.10 * np.sin(TAU * 0.9 * t + k))
    save("ship", x * np.minimum(t / 0.006, 1) * np.clip((5.5 - t) / 1.0, 0, 1), 0.7)


import sys
new = [pluck, tok, drop, swish, shimmer, ship]
# with --new only the later ones are made again
for make in new if "--new" in sys.argv else [air, held, bell, glass, chord, hums, knocks, deep] + new:
    make()
