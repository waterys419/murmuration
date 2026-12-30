#!/usr/bin/env python3
"""Makes the sounds of the firehawk and of the Phoenix out of numbers: python3 tools/lot_bird_sounds.py
Needs only numpy. Nothing is recorded and nothing is loaded."""
import os, wave
import numpy as np

R = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "lot_sounds")
rng = np.random.default_rng(29)
T = lambda s: np.arange(int(s * R)) / R
noise = lambda s: rng.standard_normal(int(s * R))

def band(x, lo, hi):
    """Only what lies between lo and hi, with soft edges."""
    f = np.fft.rfftfreq(len(x), 1 / R)
    g = 1 / (1 + (lo / np.maximum(f, 1e-6)) ** 4) if lo else np.ones(len(f))
    if hi: g = g / (1 + (f / hi) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))

def room(x, s=1.4, wet=0.25, hi=3500):
    ir = band(noise(s), 120, hi) * np.exp(-T(s) * 4.5 / s); ir /= np.sqrt(np.sum(ir ** 2))
    n = len(x) + len(ir); w = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
    y = np.zeros(n); y[:len(x)] = x
    return y * (1 - wet) + w * wet

def loop(x, fade):
    n = int(fade * R); a = np.linspace(0, 1, n)
    y = x[:-n].copy(); y[:n] = x[:n] * np.sqrt(a) + x[-n:] * np.sqrt(1 - a)
    return y

def ends(x, a=0.01, b=0.1):
    n = int(a * R); m = int(b * R); x = x.copy()
    x[:n] *= np.linspace(0, 1, n) ** 2; x[-m:] *= np.linspace(1, 0, m) ** 2
    return x

def save(name, x, peak):
    x = x - np.mean(x); x = x / max(np.max(np.abs(x)), 1e-9) * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(R); f.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())

def snaps(s, rate, lo, hi):
    """The crackle of fire: many tiny cracks."""
    n = int(s * R); y = np.zeros(n + R)
    for _ in range(rng.poisson(rate * s)):
        at = rng.integers(0, n); f = np.exp(rng.uniform(np.log(lo), np.log(hi))); d = rng.uniform(0.0008, 0.005); m = int(d * 9 * R); t = np.arange(m) / R
        y[at:at + m] += np.exp(-t / d) * (np.sin(2 * np.pi * f * t) * 0.5 + rng.standard_normal(m) * 0.5) * min(rng.pareto(2.6) * 0.16 + 0.03, 0.8)
    return y[:n]

def slow(s, rate, lo=0.0, hi=1.0):
    k = max(int(s * rate) + 3, 4); p = rng.random(k); x = np.linspace(0, k - 1.001, int(s * R)); i = x.astype(int); u = x - i; u = u * u * (3 - 2 * u)
    return lo + (hi - lo) * (p[i] * (1 - u) + p[np.minimum(i + 1, k - 1)] * u)

def swell(t, up, down, s):
    return np.clip(t / up, 0, 1) ** 1.6 * np.clip((s - t) / down, 0, 1) ** 1.4

def voice(t, line, breath=0.02, warm=1.0):
    """A soft voice that is almost a flute and almost a string: line is [(time, note height in Hz)]."""
    f = np.exp(np.interp(t, [q[0] for q in line], [np.log(q[1]) for q in line]))
    k = int(0.09 * R); f = np.convolve(np.pad(f, k, mode="edge"), np.ones(k) / k, "same")[k:-k]
    f = f * (1 + 0.0045 * np.sin(2 * np.pi * 4.6 * t) * np.clip(t / 0.8, 0, 1)); ph = 2 * np.pi * np.cumsum(f) / R
    x = np.sin(ph) + 0.34 * warm * np.sin(2 * ph + 0.3) + 0.13 * warm * np.sin(3 * ph + 1.0) + 0.05 * np.sin(4 * ph)
    return x + breath * band(rng.standard_normal(len(t)), 700, 3200) * 3

def main():
    os.makedirs(OUT, exist_ok=True)
    # his cry: falling, a little rough, and it crackles
    s = 1.25; t = T(s)
    f = np.interp(t, [0, 0.08, 0.30, 0.85, s], [1650, 2350, 2150, 1500, 1180]); f *= 1 + 0.020 * np.sin(2 * np.pi * 31 * t) * np.interp(t, [0, 0.2, s], [0.2, 1, 1])
    ph = 2 * np.pi * np.cumsum(f) / R
    x = np.sin(ph) + 0.45 * np.sin(2 * ph + 0.6) + 0.20 * np.sin(3 * ph)
    x *= 1 - 0.42 * np.clip(slow(s, 70), 0, 1); x += band(noise(s), 1500, 5200) * 0.55
    x = x * np.interp(t, [0, 0.07, 0.4, 0.9, s], [0, 1, 0.85, 0.35, 0]) + snaps(s, 80, 900, 5200) * 1.1 * np.interp(t, [0, 0.1, 0.9, s], [0, 1, 0.6, 0])
    save("hawk", ends(room(x, 1.8, 0.34, 4200), 0.03, 0.5), 0.50)
    # a wing beat like a fire in the wind: his quick, hers slow and wide
    s = 0.55; t = T(s); e = np.interp(t, [0, 0.13, 0.26, s], [0, 1, 0.42, 0]) ** 1.4
    save("beat", ends(band(noise(s), 55, 420) * e * 2.2 + band(noise(s), 420, 1900) * e ** 2 * 0.55 + snaps(s, 34, 700, 3800) * e * 0.8, 0.02, 0.15), 0.62)
    s = 1.5; t = T(s); e = np.interp(t, [0, 0.42, 0.75, s], [0, 1, 0.5, 0]) ** 1.5
    save("beat_soft", ends(band(noise(s), 45, 260) * e * 2.4 + band(noise(s), 260, 1100) * e ** 2 * 0.42 + snaps(s, 9, 900, 3000) * e * 0.25, 0.05, 0.4), 0.50)
    # you are big enough: two warm notes under a soft breath of fire
    s = 2.6; t = T(s); x = np.zeros(len(t))
    for q, fr in enumerate((293.66, 440.0)):
        i = int(q * 0.28 * R); tt = t[:len(t) - i]
        x[i:] += (np.sin(2 * np.pi * fr * tt) + 0.3 * np.sin(4 * np.pi * fr * tt) + 0.1 * np.sin(6 * np.pi * fr * tt)) * np.minimum(tt * 9, 1) * np.exp(-tt * 1.9)
    x += band(noise(s), 200, 1400) * np.minimum(t * 3, 1) * np.exp(-t * 2.2) * 0.8
    save("ready", ends(room(x, 1.6, 0.3), 0.03, 0.6), 0.45)
    # all the sparks pull together, and there he is
    s = 2.3; t = T(s); u = t / s
    x = band(noise(s), 120, 800) * u ** 1.6 * 1.5 + band(noise(s), 800, 3000) * u ** 2.4 * 0.6 + snaps(s, 70, 900, 5000) * u * 0.9
    f = np.interp(u, [0, 0.8, 1], [110, 220, 247]); x += np.sin(2 * np.pi * np.cumsum(f) / R) * u ** 2 * 0.6
    save("gather", ends(room(x * np.interp(u, [0, 0.12, 0.84, 1], [0, 0.6, 1, 0]), 1.0, 0.2), 0.08, 0.5), 0.60)
    # he folds his wings
    s = 1.7; t = T(s); u = t / s
    x = band(noise(s), 180, 900) * np.interp(u, [0, 0.35, 1], [0, 1, 0]) * 1.4 + band(noise(s), 900, 3200) * np.interp(u, [0, 0.5, 1], [0, 0.55, 0])
    save("dive", ends(x, 0.05, 0.5), 0.50)
    # and he is there: a soft deep whoomp with sparks, no bang
    s = 1.7; t = T(s); e = np.minimum(t * 22, 1) * np.exp(-t * 4.2)
    x = band(noise(s), 40, 240) * e * 3 + np.sin(2 * np.pi * np.cumsum(74 * np.exp(-t * 5) + 38) / R) * e * 0.9 + band(noise(s), 240, 1700) * e ** 1.6 * 0.9 + snaps(s, 80, 700, 4600) * np.exp(-t * 2.4) * 0.8
    save("strike", ends(room(np.tanh(x), 1.4, 0.25, 2600), 0.012, 0.4), 0.70)
    # claws close
    s = 0.5; t = T(s)
    x = band(noise(s), 300, 1700) * np.minimum(t * 60, 1) * np.exp(-t * 16) + np.sin(2 * np.pi * 210 * t) * np.exp(-t * 24) * 0.7 + snaps(s, 60, 900, 4200) * np.exp(-t * 7)
    save("take", ends(x, 0.004, 0.1), 0.55)
    # the fires lie down: one long breath out
    s = 3.6; t = T(s); u = t / s
    x = band(noise(s), 60, 420) * np.interp(u, [0, 0.12, 1], [0, 1, 0]) ** 1.3 * 1.8 + band(noise(s), 420, 1500) * np.interp(u, [0, 0.10, 0.7, 1], [0, 0.4, 0, 0])
    save("hush", ends(room(x, 1.8, 0.3, 1800), 0.10, 1.0), 0.50)
    # she rises: a deep note, then one on top of the other, and at the end her voice opens
    s = 8.4; t = T(s); x = np.zeros(len(t))
    for q, (fr, at, amp) in enumerate(((73.42, 0.4, 0.9), (110.0, 1.2, 0.8), (146.83, 2.0, 0.7), (220.0, 2.8, 0.55), (293.66, 3.5, 0.42), (369.99, 4.2, 0.34), (440.0, 4.8, 0.28), (587.33, 5.3, 0.18))):
        env = np.clip((t - at) / 2.2, 0, 1) ** 1.8 * np.clip((s - t) / 2.6, 0, 1) ** 1.3
        for d in (-0.35, 0.0, 0.4):
            x += np.sin(2 * np.pi * (fr + d) * t + q + d * 7) * env * amp * (0.86 + 0.14 * np.sin(2 * np.pi * (0.23 + 0.05 * q) * t + q)) / 3
    x += band(noise(s), 900, 3800) * slow(s, 2.5, 0.2, 1.0) * np.interp(t, [0, 1.0, 4.6, 6.4, s], [0, 0.10, 0.20, 0.05, 0]) + snaps(s, 26, 1400, 5200) * np.interp(t, [0, 1.4, 4.6, 6.2, s], [0, 0.5, 0.8, 0.1, 0]) * 0.5
    x += voice(t, [(0, 440), (5.6, 440), (6.1, 587.33), (s, 587.33)]) * np.clip((t - 5.0) / 1.0, 0, 1) ** 2 * np.clip((s - t) / 2.0, 0, 1) ** 1.5 * 0.16
    save("rise", ends(room(x, 2.6, 0.34, 4200), 0.2, 1.4), 0.62)
    # her big song: a slow line in D over warm fifths, and it stays soft
    for k, line in enumerate((((0, 293.66), (0.9, 293.66), (1.05, 440.0), (2.0, 440.0), (2.15, 493.88), (2.7, 493.88), (2.85, 440.0), (3.7, 440.0), (3.9, 369.99), (6.0, 369.99)),
                              ((0, 369.99), (0.8, 369.99), (0.95, 493.88), (1.7, 493.88), (1.85, 587.33), (2.9, 587.33), (3.1, 493.88), (3.8, 493.88), (4.0, 440.0), (6.0, 440.0)),
                              ((0, 440.0), (1.0, 440.0), (1.15, 369.99), (1.8, 369.99), (1.95, 329.63), (2.6, 329.63), (2.8, 440.0), (3.8, 440.0), (4.0, 587.33), (6.0, 587.33)))):
        s = 6.0; t = T(s); env = swell(t, 0.55, 2.4, s)
        x = voice(t, line) * env * 0.55 + voice(t, [(a, f * 0.5) for a, f in line], 0.0, 0.6) * env * 0.35
        for fr in (146.83, 220.0, 293.66):
            x += np.sin(2 * np.pi * fr * t + 0.5 * np.sin(2 * np.pi * 0.3 * t + fr)) * swell(t, 1.4, 2.6, s) * 0.20
        x += band(noise(s), 1400, 4200) * swell(t, 1.2, 3.0, s) * 0.10
        save("song_%d" % k, ends(room(x, 2.8, 0.38, 4800), 0.08, 1.2), 0.62)
    # while she flies there is only a warm hum, like a hearth in the next room
    s = 12.0; t = T(s); x = np.zeros(len(t))
    for q, fr in enumerate((73.5, 110.0, 146.5, 220.0, 277.5, 330.0)):
        x += np.sin(2 * np.pi * fr * t + q) * slow(s, 0.5, 0.25, 1.0) * (0.9, 0.7, 0.55, 0.30, 0.13, 0.12)[q]
    x += band(noise(s), 90, 400) * slow(s, 1.5, 0.1, 0.5) * 0.8 + snaps(s, 5, 900, 3000) * 0.5
    save("hearth", loop(x, 2.0), 0.50)
    # something stands up again
    s = 3.0; t = T(s); x = np.zeros(len(t))
    for q, fr in enumerate((220.0, 329.63, 440.0, 554.37)):
        x += np.sin(2 * np.pi * fr * t) * np.clip((t - q * 0.32) / 0.7, 0, 1) ** 1.5 * np.clip((s - t) / 1.8, 0, 1) ** 1.6 * (0.7, 0.5, 0.35, 0.2)[q]
    x += band(noise(s), 100, 500) * swell(t, 0.8, 1.9, s) * 0.9
    save("mend", ends(room(x, 1.8, 0.34, 3800), 0.08, 0.7), 0.50)
    # she folds her wings, and it is a spark again
    s = 5.2; t = T(s)
    x = voice(t, [(0, 440.0), (1.1, 440.0), (1.3, 369.99), (2.2, 369.99), (2.4, 293.66), (s, 293.66)], 0.03) * swell(t, 0.6, 2.8, s) * 0.5
    for fr in (73.42, 146.83, 220.0): x += np.sin(2 * np.pi * fr * t) * swell(t, 0.9, 3.0, s) * 0.3
    save("home", ends(room(x, 2.6, 0.36, 4200), 0.1, 1.2), 0.52)
    print("made the sounds of both birds")

main()
