#!/usr/bin/env python3
"""Makes every sound of Backlot 9 out of numbers. Run it from anywhere: python3 tools/lot_sounds.py
Needs numpy and scipy. Nothing is recorded and nothing is loaded."""
import os, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

R = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "lot_sounds")
rng = np.random.default_rng(9)
T = lambda s: np.arange(int(s * R)) / R
noise = lambda s: rng.standard_normal(int(s * R))

def band(x, lo, hi, order=2):
    if lo and hi: sos = butter(order, [lo, hi], "bandpass", fs=R, output="sos")
    elif hi: sos = butter(order, hi, "lowpass", fs=R, output="sos")
    else: sos = butter(order, lo, "highpass", fs=R, output="sos")
    return sosfilt(sos, x)

def loop(x, fade):
    """Blend the end into the beginning, so that it goes round without a seam."""
    n = int(fade * R); a = np.linspace(0, 1, n)
    y = x[:-n].copy(); y[:n] = x[:n] * np.sqrt(a) + x[-n:] * np.sqrt(1 - a)
    return y

def room(x, s=1.2, wet=0.25, hi=3500):
    ir = band(noise(s), 120, hi) * np.exp(-T(s) * 4.5 / s)
    ir /= np.sqrt(np.sum(ir ** 2))
    w = fftconvolve(x, ir)
    y = np.zeros(len(w)); y[:len(x)] = x
    return y * (1 - wet) + w * wet

def save(name, x, peak=0.85, rate=R):
    x = x - np.mean(x); x = x / max(np.max(np.abs(x)), 1e-9) * peak
    # soft ends for everything that is not a loop is done where it is made
    d = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(rate); f.writeframes(d.tobytes())

def ends(x, a=0.004, b=0.05):
    n = int(a * R); m = int(b * R)
    x = x.copy(); x[:n] *= np.linspace(0, 1, n); x[-m:] *= np.linspace(1, 0, m) ** 2
    return x

def snaps(s, rate, lo, hi, hard=1.0):
    """The crackle of wood: many tiny cracks, now and then a loud one."""
    n = int(s * R); y = np.zeros(n + R)
    for _ in range(rng.poisson(rate * s)):
        at = rng.integers(0, n); f = np.exp(rng.uniform(np.log(lo), np.log(hi)))
        d = rng.uniform(0.0008, 0.006); m = int(d * 9 * R)
        t = np.arange(m) / R; amp = rng.pareto(2.6) * 0.16 + 0.03
        c = np.exp(-t / d) * (np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * 0.5 + rng.standard_normal(m) * 0.6)
        y[at:at + m] += c * min(amp, 1.0) * hard
    return y[:n]

def slow(s, rate, lo=0.0, hi=1.0):
    """A line that wanders slowly between lo and hi."""
    k = max(int(s * rate) + 3, 4); p = rng.random(k)
    x = np.linspace(0, k - 1.001, int(s * R)); i = x.astype(int); u = x - i; u = u * u * (3 - 2 * u)
    return lo + (hi - lo) * (p[i] * (1 - u) + p[np.minimum(i + 1, k - 1)] * u)

def main():
    os.makedirs(OUT, exist_ok=True)
    # one spark: a thin hiss with the smallest ticks in it
    s = 6.0
    save("hiss", loop(band(noise(s), 2600, 8200) * slow(s, 3, 0.35, 1.0) * 0.10 + snaps(s, 5, 2500, 7000, 0.35), 0.8), 0.5)
    # a camp fire
    s = 9.0
    x = snaps(s, 34, 500, 5200) + band(noise(s), 180, 900) * slow(s, 5, 0.05, 0.26) + band(noise(s), 1200, 5200) * slow(s, 7, 0.01, 0.06)
    save("crackle", loop(x, 1.0), 0.9)
    # and a whole street of it
    s = 10.0
    low = band(noise(s), 32, 130, 2) * slow(s, 4, 0.55, 1.0) * 2.6
    mid = band(noise(s), 130, 520) * slow(s, 6, 0.25, 0.8) * 1.2
    air = band(noise(s), 520, 2600) * slow(s, 8, 0.05, 0.25) * 0.7
    save("roar", loop(np.tanh((low + mid + air) * 0.9), 1.4), 0.9)
    # the wind over the lot
    s = 11.0
    x = band(noise(s), 90, 420) * slow(s, 1.2, 0.15, 1.0) + band(noise(s), 500, 950) * slow(s, 0.9, 0.0, 0.22)
    save("wind", loop(x, 1.6), 0.6)
    # an old film projector, far away: the claw, the gate, the fan and the loose reel
    s = 4.0; n = int(s * R); y = np.zeros(n); per = R / 18.0
    for k in range(int(s * 18)):
        for off, f, amp in ((0.0, 2100, 1.0), (0.42, 1350, 0.55), (0.71, 2900, 0.35)):
            i = int((k + off) * per); m = int(0.012 * R)
            t = np.arange(m) / R; c = np.exp(-t * 520) * (np.sin(2 * np.pi * f * t) + rng.standard_normal(m) * 0.8)
            y[np.arange(i, i + m) % n] += c * amp * (1.0 + 0.25 * np.sin(k * 2 * np.pi / 12))
    fan = band(np.tile(noise(1.0), 5), 180, 700)[R:R + n] * 0.20
    save("projector", y + fan + 0.08 * np.sin(2 * np.pi * 120 * T(s)), 0.6)
    # wood that groans before it falls: something big that sticks and slips
    for k, (f0, f1, s) in enumerate(((58, 41, 2.6), (74, 47, 2.2), (47, 33, 3.0))):
        t = T(s); f = np.interp(t, [0, s * 0.6, s], [f0, f1 * 1.15, f1]) * (1 + 0.05 * slow(s, 9, -1, 1))
        ph = np.cumsum(f) / R; saw = (ph % 1.0) ** 3
        x = sosfilt(butter(2, [160 + 40 * k, 900], "bandpass", fs=R, output="sos"), np.diff(saw, prepend=0) * 9 + saw * 0.3)
        x += band(np.diff(saw, prepend=0) * 6, 900, 2400) * 0.4 + snaps(s, 9, 300, 2200, 0.7) * np.linspace(0.2, 1, len(t))
        x *= np.minimum(t * 3, 1) * np.interp(t, [0, s * 0.75, s], [0.5, 1, 0.0])
        save("groan_%d" % k, ends(room(x, 1.0, 0.3)), 0.85)
    # it comes down
    for k in range(3):
        s = 2.6; t = T(s)
        x = band(noise(s), 28, 120) * np.exp(-t * 4.0) * 4.5
        x += np.sin(2 * np.pi * np.cumsum(62 * np.exp(-t * 5) + 32) / R) * np.exp(-t * 5.5) * 1.3
        x += snaps(s, 90, 250, 2600, 1.4) * np.exp(-t * 2.6)
        x += band(noise(s), 300, 2200) * np.exp(-t * 6.5) * 1.1 + band(noise(s), 900, 5000) * np.exp(-((t - 0.25) ** 2) * 9) * 0.10
        save("crash_%d" % k, ends(room(np.tanh(x), 1.8, 0.3, 2200), 0.004, 0.4), 0.92)
    # a wooden letter knocks on the next one
    s = 0.9; t = T(s)
    x = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, a, d in ((143, 1.0, 9), (231, 0.6, 13), (377, 0.4, 19), (612, 0.2, 30)))
    save("knock", ends(room(x + band(noise(s), 400, 2500) * np.exp(-t * 60) * 0.9, 1.0, 0.25)), 0.9)
    # a thing catches: a soft whoomp
    for k in range(3):
        s = 0.8; t = T(s)
        env = np.minimum(t * 16, 1) * np.exp(-t * (6 + k))
        x = band(noise(s), 60, 420 + 90 * k) * env * 2.0 + band(noise(s), 420, 2200) * env ** 2 * 0.5 + snaps(s, 26, 700, 4500, 0.5) * np.exp(-t * 3)
        save("catch_%d" % k, ends(x), 0.8)
    # the big breath: in, and out
    s = 0.85; t = T(s); u = t / s
    x = band(noise(s), 150, 700) * u ** 2 * 1.4 + band(noise(s), 700, 3600) * u ** 3 * 0.7
    save("inhale", ends(x * np.interp(u, [0, 0.9, 1], [1, 1, 0]), 0.02, 0.03), 0.7)
    s = 2.4; t = T(s)
    x = band(noise(s), 35, 160) * np.exp(-t * 3.0) * 3.2 + band(noise(s), 160, 900) * np.minimum(t * 25, 1) * np.exp(-t * 3.6) * 1.6
    x += band(noise(s), 900, 5000) * np.minimum(t * 14, 1) * np.exp(-t * 3.0) * 0.45 + snaps(s, 60, 900, 5500, 0.7) * np.exp(-t * 1.8)
    save("exhale", ends(room(np.tanh(x), 1.4, 0.22), 0.004, 0.3), 0.92)
    # the clapperboard
    s = 0.5; t = T(s); x = np.zeros(len(t))
    for at, a in ((0.0, 1.0), (0.004, 0.5)):
        i = int(at * R); tt = t[:len(t) - i]
        x[i:] += a * (np.sin(2 * np.pi * 980 * tt) * np.exp(-tt * 95) + 0.7 * np.sin(2 * np.pi * 1730 * tt) * np.exp(-tt * 130) + band(noise(s), 1200, 6500)[:len(tt)] * np.exp(-tt * 110) * 1.6)
    save("clap", ends(room(x, 0.7, 0.22, 5000), 0.0005, 0.1), 0.85)
    # the film runs back: everything you heard, the wrong way round, and faster and faster
    s = 10.4; t = T(s); u = t / s
    wh = np.cumsum(np.interp(u, [0, 0.2, 0.8, 1], [9, 34, 34, 7])) / R
    gate = np.exp(-(wh % 1.0) * 7)
    x = band(noise(s), 900, 5200) * gate * 0.40
    f = np.interp(u, [0, 0.25, 0.8, 1], [120, 420, 520, 150]); x += np.sin(2 * np.pi * np.cumsum(f) / R + 1.6 * np.sin(2 * np.pi * wh)) * 0.07
    back = np.zeros(len(t))
    for at in np.arange(0.7, 9.2, 0.46):
        L = rng.uniform(0.5, 1.3); tt = T(L); c = (band(noise(L), 40, 380) * np.exp(-tt * 5) * 3.0 + snaps(L, 70, 400, 4000, 0.9) * np.exp(-tt * 4))[::-1]
        i = int(at * R); m = min(len(c), len(back) - i); back[i:i + m] += c[:m] * rng.uniform(0.35, 0.9)
    x += back * np.interp(u, [0, 0.15, 0.85, 1], [0, 1, 0.8, 0])
    # a chord that opens as the city stands up again
    for q, fr in enumerate((130.81, 196.0, 261.63, 329.63, 392.0, 493.88, 587.33)):
        x += np.sin(2 * np.pi * fr * t + 0.4 * np.sin(2 * np.pi * (4.2 + q * 0.3) * t)) * np.interp(u, [0, 0.25 + q * 0.08, 0.92, 1], [0, 0.02, 0.055, 0]) * (1 - 0.06 * q)
    save("rewind", ends(room(x, 1.6, 0.25, 6000)[:int(11.6 * R)], 0.05, 0.9), 0.8)
    # water
    s = 5.0; save("sprinkler", loop(band(noise(s), 1800, 9000) * (0.6 + 0.4 * np.maximum(np.sin(2 * np.pi * 3.0 * T(s)), 0) ** 3) * 0.5 + band(noise(s), 500, 1500) * slow(s, 14, 0.0, 0.3), 0.5), 0.5)
    s = 3.2; t = T(s)
    x = band(noise(s), 120, 1400) * np.minimum(t * 9, 1) * np.exp(-t * 1.9) * 1.8 + band(noise(s), 1400, 8000) * np.minimum(t * 5, 1) * np.exp(-t * 1.6) * 0.7 + band(noise(s), 30, 110) * np.exp(-t * 5) * 3
    save("splash", ends(room(x, 1.5, 0.25, 6000), 0.004, 0.5), 0.9)
    s = 1.8; t = T(s); save("steam", ends(band(noise(s), 2200, 11000) * np.minimum(t * 20, 1) * np.exp(-t * 2.8), 0.004, 0.3), 0.6)
    # the truck
    s = 3.0; t = T(s); ph = 2 * np.pi * 27 * t
    x = sum(np.sin(ph * k + k) / k for k in (1, 2, 3, 4, 6)) * (0.8 + 0.2 * np.sin(2 * np.pi * 9 * t)) + band(np.tile(noise(1.0), 3), 200, 900) * 0.35
    save("truck", loop(np.tanh(x), 0.3), 0.6)
    # the gorilla's motors: they start up, whirr, and tick
    s = 7.0; t = T(s); f = np.interp(t, [0, 1.6, 5.6, s], [6, 74, 74, 12]); ph = np.cumsum(f) / R
    x = (np.abs((ph * 2) % 2 - 1) - 0.5) * 0.6 + np.sin(2 * np.pi * ph * 7) * 0.18 + np.exp(-((ph * 0.25) % 1) * 22) * band(noise(s), 900, 4200) * 1.1
    save("motor", ends(room(x * np.interp(t, [0, 0.4, 5.8, s], [0, 1, 1, 0]), 0.9, 0.22)), 0.75)
    # popcorn
    s = 0.22; t = T(s); save("pop", ends(np.sin(2 * np.pi * np.cumsum(520 * np.exp(-t * 26) + 190) / R) * np.exp(-t * 42) + band(noise(s), 700, 5000) * np.exp(-t * 120) * 0.9, 0.0005, 0.05), 0.8)
    # one string of an old piano (the game plays it at every height)
    s = 2.4; t = T(s); f0 = 392.0; x = np.zeros(len(t))
    for d in (-0.9, 0.0, 1.1):
        for k in range(1, 10):
            fk = (f0 + d) * k * np.sqrt(1 + 0.0006 * k * k)
            x += np.sin(2 * np.pi * fk * t + k * d) / k ** 1.25 * np.exp(-t * (1.7 + 0.75 * k))
    x += band(noise(s), 200, 1800) * np.exp(-t * 90) * 0.7
    save("piano", ends(room(x, 0.9, 0.18), 0.001, 0.3), 0.8)
    # fireworks
    s = 1.0; t = T(s); save("rocket", ends(band(noise(s), 900, 7000) * np.minimum(t * 30, 1) * np.exp(-t * 3.2) + 0.25 * np.sin(2 * np.pi * np.cumsum(700 + 1500 * t) / R) * np.exp(-t * 4), 0.002, 0.2), 0.6)
    s = 2.6; t = T(s); x = band(noise(s), 40, 260) * np.exp(-t * 6) * 3 + np.sin(2 * np.pi * np.cumsum(90 * np.exp(-t * 9) + 40) / R) * np.exp(-t * 7)
    late = np.zeros(len(t)); i = int(0.35 * R); late[i:] = snaps(s, 120, 1800, 8000, 0.8)[:len(t) - i] * np.exp(-t[:len(t) - i] * 2.4)
    save("boom", ends(room(np.tanh(x) + late * 0.7, 2.0, 0.35, 3000), 0.004, 0.5), 0.85)
    # the donut and the wheel rolling, and the saucer
    s = 2.4; t = T(s); save("roll", loop(band(noise(s), 40, 260) * (0.55 + 0.45 * np.sin(2 * np.pi * 2.5 * t)) * 2 + snaps(s, 30, 200, 1500, 0.8), 0.3), 0.8)
    s = 2.0; t = T(s); v = 2 * np.pi * np.cumsum(330 + 46 * np.sin(2 * np.pi * 3 * t)) / R
    save("whirr", loop((np.sin(v) + 0.5 * np.sin(v * 1.5 + 1) + 0.25 * np.sin(v * 2.02)) * (0.75 + 0.25 * np.sin(2 * np.pi * 6 * t)), 0.25), 0.5)
    # a secret
    s = 2.6; x = np.zeros(int(s * R))
    for q, fr in enumerate((659.25, 783.99, 987.77, 1318.5)):
        i = int(q * 0.10 * R); tt = np.arange(len(x) - i) / R
        x[i:] += (np.sin(2 * np.pi * fr * tt) + 0.35 * np.sin(2 * np.pi * fr * 2.756 * tt) * np.exp(-tt * 9)) * np.exp(-tt * 2.6)
    save("chime", ends(room(x, 1.4, 0.3, 7000), 0.002, 0.5), 0.55)
    print("made", len(os.listdir(OUT)), "files")

main()
