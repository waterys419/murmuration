"""Makes every sound of Dry Feather from nothing but sums: wind, creaks, hooves, a far train,
the church bell and a few plain stand-in notes for the saloon piano.
Run from the repo:  python3 tools/west_sounds.py   (needs numpy). Writes game/west_sounds/*.wav"""
import os, sys, wave
import numpy as np

R = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "west_sounds")
rng = np.random.default_rng(1873)


def save(name, x, peak=0.8):
    x = np.asarray(x, dtype=float)
    x = x / max(np.abs(x).max(), 1e-9) * peak
    pcm = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1 if x.ndim == 1 else 2)
        f.setsampwidth(2)
        f.setframerate(R)
        f.writeframes(pcm.tobytes())
    print(f"{name:14s} {len(x)/R:6.2f} s  rms {np.sqrt((x**2).mean()):.3f}")


def shaped(n, gain, seed=None):
    """Noise with a given spectrum. It wraps round, so it loops with no seam."""
    r = rng if seed is None else np.random.default_rng(seed)
    f = np.fft.rfftfreq(n, 1 / R)
    s = np.fft.rfft(r.standard_normal(n)) * gain(f)
    x = np.fft.irfft(s, n)
    return x / x.std()


def band(lo, hi, soft=0.35):
    def g(f):
        f = np.maximum(f, 1.0)
        a = 1 / (1 + (lo / f) ** (2 / soft)) if lo > 0 else 1.0
        return a / (1 + (f / hi) ** (2 / soft))
    return g


def slow(n, parts, seed):
    """A smooth wander between 0 and 1 that also wraps round."""
    r = np.random.default_rng(seed)
    t = np.arange(n) / n
    x = sum(np.sin(2 * np.pi * (k * t + r.random())) / k ** 0.6 for k in range(1, parts + 1))
    return (x - x.min()) / (x.max() - x.min())


def wind(seconds, howl, low, hiss, seed):
    n = int(seconds * R)
    out = []
    swell = slow(n, 5, seed)
    for ch in range(2):
        body = shaped(n, lambda f: band(40, low)(f) / np.sqrt(np.maximum(f, 30)), seed + ch * 7)
        x = body * (0.35 + 0.65 * swell)
        # three soft voices that rise and fall in pitch as gusts pass round the corners
        for k, (base, depth) in enumerate([(310, 0.5), (480, 0.4), (730, 0.35)]):
            w = slow(n, 4, seed + 20 + k)
            f0 = base * (1 + depth * (w - 0.5) * 2 * 0.5)
            # a wandering narrow band: noise moved up to a moving middle
            nb = shaped(n, lambda f: np.exp(-(f / 26.0) ** 2), seed + 40 + k + ch * 11)
            ph = np.cumsum(2 * np.pi * f0 / R)
            ph += (np.round(ph[-1] / (2 * np.pi)) * 2 * np.pi - ph[-1]) * np.arange(n) / n
            x = x + howl * nb * np.sin(ph) * w ** 2 * swell * (0.8 ** k)
        x = x + hiss * shaped(n, lambda f: band(2200, 9000)(f), seed + 90 + ch) * (0.2 + 0.8 * slow(n, 9, seed + 60) * swell)
        out.append(x)
    return np.stack(out, 1)


def env(n, attack, decay):
    t = np.arange(n) / R
    return np.minimum(t / attack, 1.0) * np.exp(-t / decay)


def burst(n, lo, hi, attack, decay):
    m = max(n, 4096)
    return shaped(m, band(lo, hi))[:n] * env(n, attack, decay)


def hoof_dirt(k):
    n = int(0.28 * R)
    t = np.arange(n) / R
    f = 64 + 14 * rng.random() + 58 * np.exp(-t / 0.018)
    thump = np.sin(2 * np.pi * np.cumsum(f) / R) * env(n, 0.003, 0.042 + 0.012 * rng.random())
    grit = burst(n, 260, 1500, 0.002, 0.026) * 0.20 + burst(n, 1500, 5200, 0.004, 0.034) * 0.045
    late = np.zeros(n)
    d = int((0.018 + 0.012 * rng.random()) * R)
    late[d:] = burst(n - d, 500, 3000, 0.004, 0.03) * 0.07
    return thump + grit + late


def hoof_wood(k):
    n = int(0.42 * R)
    t = np.arange(n) / R
    pitch = 0.9 + 0.2 * rng.random()
    x = np.zeros(n)
    for f, a, d in [(118, 0.9, 0.075), (196, 1.0, 0.060), (331, 0.7, 0.042), (523, 0.45, 0.030), (871, 0.28, 0.018), (1430, 0.16, 0.011)]:
        f *= pitch * (1 + 0.03 * rng.standard_normal())
        x += a * np.sin(2 * np.pi * f * t + rng.random()) * env(n, 0.0012, d)
    x += burst(n, 900, 5000, 0.0008, 0.007) * 0.25
    # the hollow under the boards answers a moment later
    d = int(0.021 * R)
    x[d:] += 0.35 * x[:-d]
    return x


def creak(k):
    dur = 0.5 + 0.45 * rng.random()
    n = int((dur + 0.15) * R)
    m = int(dur * R)
    t = np.arange(m) / m
    rate = (46 + 34 * rng.random()) * (0.7 + 1.1 * np.sin(np.pi * t ** (0.7 + 0.5 * rng.random())) + 0.12 * np.sin(2 * np.pi * 3 * t))
    ph = np.cumsum(rate) / R
    x = np.zeros(n)
    hits = np.flatnonzero(np.diff(np.floor(ph)) > 0)
    for h in hits:
        x[h] += (0.6 + 0.8 * rng.random()) * np.sin(np.pi * h / m) ** 0.7
    # iron and dry wood ring at these places
    f = np.fft.rfftfreq(n, 1 / R)
    g = np.zeros_like(f)
    for c, q, a in [(410, 9, 0.7), (760, 13, 1.0), (1230, 15, 0.75), (2100, 16, 0.4), (3300, 12, 0.18)]:
        c *= 0.92 + 0.16 * rng.random()
        g += a / np.sqrt(1 + (q * (f / c - c / np.maximum(f, 1))) ** 2)
    return np.fft.irfft(np.fft.rfft(x) * g, n) * np.minimum(np.arange(n)[::-1] / (0.05 * R), 1)


def room(x, seconds, wet, bright, seed, stereo=True):
    """Put a sound in a space: a tail of fading noise."""
    n = int(seconds * R)
    t = np.arange(n) / R
    out = []
    for ch in range(2 if stereo else 1):
        tail = shaped(n, band(90, bright), seed + ch) * np.exp(-t / (seconds * 0.22))
        tail /= np.sqrt((tail ** 2).sum())
        size = len(x) + n
        y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(tail, size), size)
        dry = np.concatenate([x, np.zeros(n)])
        out.append(dry * (1 - wet) + y * wet)
    return np.stack(out, 1) if stereo else out[0]


# how high the whistle may be: the three notes of its chord
WHISTLES = {"a_bit_higher": (523.3, 659.3, 784.0), "high": (659.3, 830.6, 987.8), "highest": (784.0, 987.8, 1174.7)}


def whistle(notes=WHISTLES["high"]):
    """A bright old three-note steam whistle, two long, one short, one long, across the prairie."""
    calls = [(0.0, 1.7), (2.2, 1.6), (4.2, 0.55), (5.1, 2.5)]
    n = int(8.2 * R)
    x = np.zeros(n)
    flow = shaped(8 * R, band(0, 9), 41)  # steam never blows quite evenly
    for c, (start, long) in enumerate(calls):
        m = int(long * R)
        t = np.arange(m) / R
        left = long - t
        press = np.minimum(t / 0.07, 1) ** 1.5 * np.minimum(left / 0.24, 1).clip(0) ** 0.9
        shake = flow[c * R:c * R + m]
        y = np.zeros(m)
        for k, (f, a) in enumerate(zip(notes, (1.0, 0.82, 0.66))):
            # a quick scoop up, each note a moment after the last, and a little drop at the end
            bend = 1 - 0.17 * np.exp(-t / (0.045 + 0.012 * k)) - 0.075 * np.maximum(0, 1 - left / 0.26) ** 2
            bend *= 1 + 0.0016 * np.sin(2 * np.pi * (5.0 + 0.3 * k) * t + f) + 0.0011 * shake
            ph = 2 * np.pi * np.cumsum(f * bend) / R
            tone = np.sin(ph) + 0.16 * np.sin(2 * ph + 0.4) + 0.13 * np.sin(3 * ph + 1.1) + 0.03 * np.sin(4 * ph)
            y += a * tone * np.minimum(t / (0.05 + 0.02 * k), 1) * (1 + 0.07 * shake)
        # the steam itself: a breath round the notes, a hiss above them, and most of it at the start
        breath = shaped(5 * R, band(notes[0] * 0.8, notes[2] * 1.9), 50 + c)[:m] * 0.34
        hiss = shaped(5 * R, band(2300, 6500), 60 + c)[:m] * 0.55
        y += (breath + hiss) * (1 + 1.5 * np.exp(-t / 0.07))
        s = int(start * R)
        x[s:s + m] += y * press
    # a little way off: the very top is softer, and the land answers
    f = np.fft.rfftfreq(n, 1 / R)
    x = np.fft.irfft(np.fft.rfft(x) / (1 + (f / 4200) ** 2), n)
    y = room(x, 4.0, 0.42, 1700, 31)
    fade = np.minimum(np.arange(len(y))[::-1] / (1.2 * R), 1)
    return y * fade[:, None]


def loud(x):
    """How loud the loudest third of a second is to an ear, which hears high notes better than low ones."""
    f = np.fft.rfftfreq(len(x), 1 / R)
    q = f ** 2
    ear = 1.2589 * 12194.0 ** 2 * q * q / ((q + 20.6 ** 2) * np.sqrt((q + 107.7 ** 2) * (q + 737.9 ** 2)) * (q + 12194.0 ** 2))
    y = np.fft.irfft(np.fft.rfft(x, axis=0) * ear[:, None], len(x), axis=0)
    w = R // 3
    run = np.cumsum(np.concatenate([[0.0], (y ** 2).mean(1)]))
    return np.sqrt((run[w:] - run[:-w]).max() / w)


def save_whistle(which="high"):
    """No louder to the ear than the deep whistle it used to be, so its waves must be smaller."""
    x = whistle(WHISTLES[which])
    save("whistle", x, 0.122 / loud(x) * np.abs(x).max())


def bell():
    n = int(8.5 * R)
    t = np.arange(n) / R
    x = np.zeros(n)
    f0 = 233.0
    for r, a, d in [(0.5, 0.45, 3.6), (1.0, 1.0, 2.5), (1.183, 0.7, 2.0), (1.506, 0.45, 1.5), (2.0, 0.8, 1.2), (2.514, 0.35, 0.8), (3.011, 0.25, 0.55), (4.166, 0.16, 0.3), (5.43, 0.1, 0.18)]:
        for det in (-0.0009, 0.0009):
            x += 0.5 * a * np.sin(2 * np.pi * f0 * r * (1 + det) * t + r) * np.exp(-t / d)
    y = np.zeros(n)
    y += x * np.minimum(t / 0.002, 1)
    # the clapper swings back twice, softer
    for when, a in [(1.75, 0.62), (3.5, 0.33)]:
        s = int(when * R)
        y[s:] += a * x[:n - s]
    return y * np.minimum(np.arange(n)[::-1] / (1.5 * R), 1)


def note(midi, long, hard):
    """One struck piano string pair, an old one, a little out of tune."""
    n = int((long + 0.5) * R)
    t = np.arange(n) / R
    f = 440 * 2 ** ((midi - 69) / 12)
    x = np.zeros(n)
    stiff = 0.0004
    for cents, side in ((-7.0, 0.5), (6.0, 0.5)):
        g = f * 2 ** (cents / 1200)
        for k in range(1, 15):
            fk = g * k * np.sqrt(1 + stiff * k * k)
            if fk > 7000:
                break
            a = side / k ** (1.25 - 0.25 * hard) * abs(np.sin(np.pi * k / 7.3))
            x += a * np.sin(2 * np.pi * fk * t + 0.7 * k) * (0.7 * np.exp(-t * (2.2 + 0.7 * k)) + 0.3 * np.exp(-t * (0.7 + 0.22 * k)))
    x *= np.minimum(t / 0.0018, 1)
    x += burst(n, 200, 1800, 0.001, 0.012) * 0.03
    off = np.clip((long + 0.10 - t) / 0.10, 0, 1)
    return x * off * hard


def piano():
    """Not a tune, only a place for one: plain chords, bass and off-beat, that go round."""
    beat = 0.5
    bars = [("C", [36, 43], [60, 64, 67]), ("C", [40, 43], [60, 64, 67]), ("F", [41, 36], [60, 65, 69]), ("F", [41, 45], [60, 65, 69]),
            ("G", [43, 38], [59, 62, 65]), ("G", [43, 47], [59, 62, 65]), ("C", [36, 43], [60, 64, 67]), ("C", [36, 31], [60, 64, 67])]
    total = int(len(bars) * 4 * beat * R)
    x = np.zeros(total)
    r = np.random.default_rng(3)

    def put(at, midi, long, hard):
        y = note(midi, long, hard)
        s = int((at + 0.006 * r.standard_normal()) * R) % total
        idx = (s + np.arange(len(y))) % total  # what rings past the end comes round to the start
        np.add.at(x, idx, y)
    for b, (_, bass, chord) in enumerate(bars):
        for q in range(4):
            at = (b * 4 + q) * beat
            if q % 2 == 0:
                put(at, bass[q // 2], beat * 0.9, 0.95)
                put(at, bass[q // 2] + 12, beat * 0.8, 0.5)
            else:
                for m in chord:
                    put(at, m, beat * 0.45, 0.5 + 0.08 * r.random())
        # four soft notes up the same chord, once a bar
        for k, m in enumerate([chord[0], chord[1], chord[2], chord[1]]):
            put((b * 4 + k) * beat + beat * 0.5, m + 12, beat * 0.42, 0.34)
    wet = room(np.concatenate([x, x, x]), 0.9, 0.25, 2600, 9, stereo=False)
    y = wet[total:2 * total]
    f = np.fft.rfftfreq(total, 1 / R)
    return np.fft.irfft(np.fft.rfft(y) / (1 + (f / 3600) ** 4) ** 0.5, total)


def chuff(k):
    """One breath of the engine."""
    n = int(0.42 * R)
    x = burst(n, 90, 900, 0.018, 0.085) + 0.30 * burst(n, 900, 3200, 0.012, 0.06)
    t = np.arange(n) / R
    return x + 0.5 * np.sin(2 * np.pi * (62 + 5 * k) * t) * env(n, 0.012, 0.07)


def train_bell():
    n = int(2.2 * R)
    t = np.arange(n) / R
    x = sum(a * np.sin(2 * np.pi * 622 * r * t + r) * np.exp(-t / d) for r, a, d in [(0.5, 0.3, 0.9), (1, 1, 0.65), (1.19, 0.5, 0.5), (1.5, 0.3, 0.4), (2.02, 0.45, 0.3), (2.9, 0.18, 0.15)])
    return x * np.minimum(t / 0.004, 1) * np.minimum(np.arange(n)[::-1] / (0.4 * R), 1)


def steam():
    n = int(2.6 * R)
    return burst(n, 900, 6500, 0.10, 0.75) * np.minimum(np.arange(n)[::-1] / (0.5 * R), 1)


def passed(x, lo, hi, order=2):
    """Only what lies between two pitches is left."""
    n = len(x)
    f = np.fft.rfftfreq(2 * n, 1 / R)
    g = 1 / np.sqrt(1 + (f / hi) ** (2 * order))
    if lo > 0:
        g = g / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(x, 2 * n) * g, 2 * n)[:n]


def shot(k):
    """An old six-shooter in the open: a sharp crack, a deep boom behind it, and the echo that
    comes back off one rock after another and rolls away. Five of them, no two alike."""
    r = np.random.default_rng(1870 + k)
    long = 4.2
    n = int(long * R)
    t = np.arange(n) / R
    # the crack: the air jumps up and falls back within a thousandth of a second or two
    d = 0.0011 * r.uniform(0.85, 1.2)
    snap = np.where(t < 0.00006, t / 0.00006, (1 - t / d) * np.exp(-1.4 * t / d))
    hiss = passed(r.standard_normal(n), 900, 11000)
    hiss /= np.abs(hiss[:R // 10]).max()
    crack = 1.6 * snap + 2.6 * hiss * np.exp(-t / 0.0075) + 0.62 * hiss * np.exp(-t / 0.034)
    # the boom: a deep push that drops in pitch, with powder smoke tearing out after it
    f = r.uniform(76, 90) + 150 * np.exp(-t / 0.020)
    push = np.sin(2 * np.pi * np.cumsum(f) / R) * np.minimum(t / 0.0015, 1) * np.exp(-t / 0.085)
    tear = passed(r.standard_normal(n), 190, 1500)
    tear = tear / tear.std() * np.minimum(t / 0.002, 1) * np.exp(-t / 0.050)
    near = np.tanh(1.5 * (crack + 0.62 * push + 0.46 * tear))
    # the street answers at once from the house fronts, and is gone again
    for q in range(6):
        s = int(r.uniform(0.018, 0.085) * R)
        near[s:] += passed(near[:-s], 150, 3200) * r.uniform(0.05, 0.14)
    # and then the rocks, each further off and duller than the last
    far = np.zeros(n)
    at = r.uniform(0.24, 0.32)
    loud = 0.34
    body = near[:int(0.35 * R)]
    while at < long - 0.7:
        dull = 3600 * np.exp(-at * 0.85) + 420
        s = int(at * R)
        # no rock is flat: each one gives back a small crowd of echoes
        for q in range(5):
            u = s + int(abs(r.normal(0, 0.030 + 0.030 * at)) * R)
            y = passed(body, 130, dull) * loud * r.uniform(0.35, 1.0) * (1 if r.random() < 0.7 else -1)
            m = min(len(y), n - u)
            far[u:u + m] += y[:m]
        at += r.uniform(0.16, 0.40)
        loud *= r.uniform(0.60, 0.92)
    # a low roll under all of them, rising and falling as it goes out over the prairie
    roll = passed(r.standard_normal(n), 80, 480)
    roll = roll / roll.std() * np.clip(t / 0.30, 0, 1) * np.exp(-t / 0.85) * (0.45 + 0.55 * slow(n, 7, 900 + k))
    x = near + far + 0.115 * roll
    return x * np.clip((long - t) / 0.8, 0, 1)


def tick(r, tones, long, grit):
    """Two bits of steel meeting."""
    n = int(0.12 * R)
    t = np.arange(n) / R
    x = sum(a * np.sin(2 * np.pi * f * r.uniform(0.97, 1.03) * t + r.random() * 6) * np.exp(-t / (long * c)) for f, a, c in tones)
    h = passed(r.standard_normal(n), 1800, 9000)
    return x + grit * h / np.abs(h).max() * np.exp(-t / 0.0022)


def loading(k):
    """Six new cartridges: the gate opens, then for each one a click of the cylinder and a small
    brass slide, a quarter of a second apart, and the gate snaps shut."""
    r = np.random.default_rng(660 + k)
    n = int(1.62 * R)
    x = np.zeros(n)

    def put(at, y, loud):
        s = int(at * R)
        m = min(len(y), n - s)
        x[s:s + m] += y[:m] * loud

    small = [(2150, 0.5, 1.0), (3480, 0.4, 0.8), (5320, 0.3, 0.5)]
    put(0.03, tick(r, [(1240, 0.6, 1.2), (2620, 0.4, 0.8)], 0.010, 0.5), 0.55)
    for q in range(6):
        at = 0.155 + q * 0.235 + r.uniform(-0.012, 0.012)
        put(at, tick(r, small, 0.0055, 0.55), 0.42 * r.uniform(0.8, 1.1))
        m = int(0.055 * R)
        slide = passed(r.standard_normal(m), 2400, 7600)
        slide *= np.sin(np.pi * np.arange(m) / m) ** 1.5 / np.abs(slide).max()
        put(at + 0.050, slide, 0.09)
        put(at + 0.102, tick(r, [(1720, 0.5, 1.0), (4100, 0.35, 0.7)], 0.006, 0.4), 0.30 * r.uniform(0.8, 1.1))
    put(1.50, tick(r, [(690, 0.7, 1.6), (1530, 0.5, 1.1), (3050, 0.3, 0.7)], 0.012, 0.7), 0.9)
    return x


def empty():
    """The hammer falls and there is nothing under it."""
    r = np.random.default_rng(6)
    return tick(r, [(980, 0.6, 1.2), (2240, 0.5, 0.9), (4300, 0.3, 0.5)], 0.008, 0.6)


def thud(k):
    n = int(0.22 * R)
    return hoof_wood(k)[:n] * env(n, 0.001, 0.05)


def pof():
    """A bird turned into feathers."""
    n = int(0.45 * R)
    return burst(n, 200, 1500, 0.012, 0.07) + 0.25 * burst(n, 1800, 5000, 0.05, 0.10)


def boot(k, wood):
    n = int(0.22 * R)
    t = np.arange(n) / R
    if wood:
        x = hoof_wood(k)[:n] * env(n, 0.001, 0.045) + 0.3 * np.sin(2 * np.pi * 92 * t) * env(n, 0.002, 0.04)
    else:
        x = 0.8 * np.sin(2 * np.pi * 74 * t) * env(n, 0.004, 0.026) + 0.42 * burst(n, 300, 2300, 0.006, 0.030)
    ring = sum(np.sin(2 * np.pi * f * t + f) for f in (3170, 4130, 5210)) * env(n, 0.004, 0.035)  # a spur
    return x / np.abs(x).max() + 0.03 * ring


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    only_new = "--new" in sys.argv
    # the whistle alone, and how high:  --whistle a_bit_higher | high | highest
    if "--whistle" in sys.argv:
        save_whistle((sys.argv[sys.argv.index("--whistle") + 1:] or ["high"])[0])
        sys.exit()
    # the sheriff's gun; with --gun nothing else is made again
    for k in range(5):
        save(f"shot_{k}", shot(k), 0.9)
    for k in range(3):
        save(f"load_{k}", loading(k), 0.5)
    save("empty", empty(), 0.4)
    if "--gun" in sys.argv:
        sys.exit()
    for k in range(4):
        save(f"chuff_{k}", chuff(k), 0.7)
        save(f"boot_dirt_{k}", boot(k, False), 0.6)
        save(f"boot_wood_{k}", boot(k, True), 0.6)
    for k in range(3):
        save(f"thud_{k}", thud(k), 0.6)
    save("train_bell", train_bell(), 0.5)
    save("steam", steam(), 0.5)
    save("pof", pof(), 0.6)
    if only_new:
        sys.exit()
    save("wind", wind(18, 0.55, 420, 0.05, 11), 0.7)
    save("storm", wind(14, 0.75, 700, 0.30, 57), 0.8)
    for k in range(5):
        save(f"dirt_{k}", hoof_dirt(k), 0.8)
        save(f"wood_{k}", hoof_wood(k), 0.8)
    for k in range(5):
        save(f"creak_{k}", creak(k), 0.6)
    save_whistle()
    save("bell", bell(), 0.7)
    save("piano", piano(), 0.75)
