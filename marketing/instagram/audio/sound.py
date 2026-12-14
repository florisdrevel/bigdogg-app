"""BigDogg Reel sound: the house theme (original, synthesized here, free to use) and sound effects.

The theme is a funk loop in E dorian at 100 BPM (one bar = 2.4 s): drums, slap-style synth bass,
clav stabs, an electric-piano pad and a brass-synth hook. Every Reel uses the same theme so it
becomes recognisable. Cut Reels on the bar grid (multiples of 2.4 s) so cuts land on downbeats.

Usage:
    python3 sound.py mix events.json out.wav
events.json: {"duration": 13.5, "end_bar": 5,
              "sfx": [{"type": "whoosh", "t": 2.4}, {"type": "typing", "t": 0.1, "until": 2.3}, ...]}
The theme plays from 0, keeps going through bar `end_bar` (0-based; the end card's bar) and lands a
final hit on the next downbeat, then rings out. SFX types: whoosh, typing, pop, sparkle, ding, cash.
"""
import json, sys
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
from scipy.io import wavfile

SR = 48000
BPM = 100
BEAT = 60 / BPM
STEP = BEAT / 4            # a 16th note
BAR = BEAT * 4
SWING = 0.16 * STEP        # late off-16ths: the funk feel
rng = np.random.default_rng(7)   # fixed seed: the theme sounds identical every time


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def t_of(bar, step):
    return bar * BAR + step * STEP + (SWING if step % 2 else 0)


def env(n, a=0.002, d=0.2, s=0.0, sus_len=0.0):
    t = np.arange(n) / SR
    e = np.where(t < a, t / max(a, 1e-6), 1.0)
    rel = np.exp(-np.maximum(t - a - sus_len, 0) / d)
    return e * np.where(t < a + sus_len, 1.0, s + (1 - s) * rel)


def lp(x, f, order=2):
    return sosfilt(butter(order, min(f, SR / 2 - 100) / (SR / 2), 'low', output='sos'), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f / (SR / 2), 'high', output='sos'), x)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo / (SR / 2), hi / (SR / 2)], 'band', output='sos'), x)


def add(buf, sig, t, gain=1.0, pan=0.0):
    i = int(round(t * SR))
    if i >= buf.shape[1] or i + len(sig) <= 0:
        return
    sig = sig[max(0, -i):]
    i = max(i, 0)
    n = min(len(sig), buf.shape[1] - i)
    l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
    buf[0, i:i + n] += sig[:n] * gain * l * 1.414
    buf[1, i:i + n] += sig[:n] * gain * r * 1.414


# ---------- instruments ----------
def kick():
    n = int(0.35 * SR); t = np.arange(n) / SR
    f = 48 + 90 * np.exp(-t / 0.035)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.22)
    click = hp(rng.standard_normal(n), 3000) * np.exp(-t / 0.004) * 0.3
    return np.tanh(1.6 * (body + click))


def snare(g=1.0):
    n = int(0.25 * SR); t = np.arange(n) / SR
    noise = bp(rng.standard_normal(n), 1500, 8000) * np.exp(-t / 0.09)
    tone = np.sin(2 * np.pi * 185 * t) * np.exp(-t / 0.05)
    return (0.8 * noise + 0.6 * tone) * g


def hat(open_=False):
    n = int((0.3 if open_ else 0.06) * SR); t = np.arange(n) / SR
    x = hp(rng.standard_normal(n), 7500, 4)
    return x * np.exp(-t / (0.12 if open_ else 0.018))


def crash():
    n = int(2.2 * SR); t = np.arange(n) / SR
    return hp(rng.standard_normal(n), 4000, 2) * np.exp(-t / 0.7) * 0.6


def bass(m, steps):
    dur = steps * STEP * 0.92
    n = int((dur + 0.05) * SR); t = np.arange(n) / SR
    f = hz(m)
    saw = 2 * ((f * t) % 1) - 1
    sq = np.sign(np.sin(2 * np.pi * f * t))
    x = 0.6 * saw + 0.4 * sq + 0.8 * np.sin(2 * np.pi * f * t)
    cut = 700 + 2600 * np.exp(-t / 0.06)          # snappy filter: slap feel
    out = np.zeros(n); blk = 480
    for i in range(0, n, blk):                     # time-varying low-pass in blocks
        out[i:i + blk] = lp(x[max(0, i - 2000):i + blk], cut[i])[-len(x[i:i + blk]):]
    return np.tanh(1.5 * out) * env(n, 0.003, 0.03, 0.0, dur) * 0.9


def clav(notes):
    n = int(0.22 * SR); t = np.arange(n) / SR
    x = np.zeros(n)
    for m in notes:
        f = hz(m)
        x += np.sign(np.sin(2 * np.pi * f * t)) * 0.5 + np.sin(2 * np.pi * 2 * f * t) * 0.3
    x = bp(x, 400, 4000)
    return x * np.exp(-t / 0.06) / len(notes)


def epiano(notes, dur):
    n = int((dur + 0.8) * SR); t = np.arange(n) / SR
    x = np.zeros(n)
    for m in notes:
        f = hz(m)
        mod = np.sin(2 * np.pi * f * t) * 1.2 * np.exp(-t / 0.4)
        x += np.sin(2 * np.pi * f * t + mod) * (1 + 0.3 * np.sin(2 * np.pi * 5 * t))
    return x * env(n, 0.005, 0.5, 0.25, dur) / len(notes)


def lead(m, steps):
    dur = steps * STEP * 0.95
    n = int((dur + 0.15) * SR); t = np.arange(n) / SR
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t / 0.25, 0, 1)
    x = np.zeros(n)
    for det in (-0.004, 0.004):
        ph = np.cumsum(hz(m) * (1 + det) * vib) / SR
        x += 2 * (ph % 1) - 1
    x = lp(x, 2600) * 0.5
    return np.tanh(1.4 * x) * env(n, 0.012, 0.08, 0.0, dur)


# ---------- the theme ----------
CHORDS = [[55, 59, 62, 66], [59, 61, 66, 67], [59, 62, 64, 67], [57, 63, 66, 74]]   # Em9 A13 Cmaj9 B7#9
BASS = [
    [(0, 40, 2), (3, 52, 1), (6, 50, 1), (8, 40, 2), (10, 43, 1), (11, 45, 1), (12, 47, 2), (14, 50, 1), (15, 52, 1)],
    [(0, 45, 2), (3, 57, 1), (6, 55, 1), (8, 45, 2), (10, 48, 1), (11, 49, 1), (12, 52, 2), (14, 55, 1)],
    [(0, 36, 2), (3, 48, 1), (6, 47, 1), (8, 36, 2), (10, 40, 1), (11, 43, 1), (12, 45, 1), (14, 47, 2)],
    [(0, 35, 2), (3, 47, 1), (6, 45, 1), (8, 35, 2), (10, 39, 1), (11, 42, 1), (12, 45, 1), (13, 47, 1), (14, 51, 2)],
]
HOOK = [
    [(0, 71, 2), (2, 74, 2), (4, 76, 3), (8, 74, 1), (10, 71, 2), (13, 69, 3)],
    [(0, 71, 2), (3, 67, 1), (4, 69, 4), (10, 64, 2), (12, 66, 4)],
    [(0, 71, 2), (2, 74, 2), (4, 76, 3), (8, 79, 2), (10, 78, 2), (12, 76, 4)],
    [(0, 75, 3), (4, 78, 2), (6, 75, 2), (8, 71, 6)],
]


def theme(end_bar, tail=2.2):
    """Bars 0..end_bar play the loop; a final hit lands on bar end_bar+1, then rings out."""
    hit_t = (end_bar + 1) * BAR
    total = hit_t + tail
    mus = np.zeros((2, int(total * SR) + SR))
    drums = np.zeros_like(mus)
    K, S, G, H, O = kick(), snare(), snare(0.22), hat(), hat(True)
    for b in range(end_bar + 1):
        c = b % 4
        for st in (0, 7, 10):
            add(drums, K, t_of(b, st), 0.75)
        for st in (4, 12):
            add(drums, S, t_of(b, st), 0.55, 0.05)
        for st in (6, 9, 15):
            add(drums, G, t_of(b, st), 0.5, 0.05)
        if c == 3:                                  # fill into the next loop
            for st, g in ((13, 0.25), (14, 0.35), (15, 0.5)):
                add(drums, S, t_of(b, st), g, -0.1)
        for st in range(16):
            if st == 14:
                add(drums, O, t_of(b, st), 0.22, 0.3)
            elif st != 15:
                add(drums, H, t_of(b, st), 0.28 if st % 2 == 0 else 0.16, 0.3)
        for st, m, ln in BASS[c]:
            add(mus, bass(m, ln), t_of(b, st), 0.42)
        for k, st in enumerate((2, 5, 10, 13)):
            add(mus, clav(CHORDS[c]), t_of(b, st), 0.42, -0.45 if k % 2 else 0.45)
        add(mus, epiano(CHORDS[c], BAR * 0.95), b * BAR, 0.13)
        for st, m, ln in HOOK[c]:
            add(mus, lead(m, ln), t_of(b, st), 0.3)
    # final hit: kick, crash, Em9 + low E, long ring
    add(drums, K, hit_t, 1.0); add(drums, crash(), hit_t, 0.5, 0.2)
    add(mus, epiano([40, 52] + CHORDS[0], 1.6), hit_t, 0.35)
    add(mus, lead(76, 8), hit_t, 0.18)
    add(mus, bass(40, 8), hit_t, 0.45)
    # duck the music a little on each kick (pump), then glue everything
    duck = np.ones(mus.shape[1])
    for b in range(end_bar + 1):
        for st in (0, 7, 10):
            i = int(t_of(b, st) * SR); n = int(0.18 * SR)
            duck[i:i + n] = np.minimum(duck[i:i + n], 1 - 0.35 * np.exp(-np.arange(n) / SR / 0.06))
    mix = mus * duck + drums
    mix = mix + 0.12 * reverb(mix)
    mix = np.stack([hp(mix[0], 40), hp(mix[1], 40)])
    return mix[:, :int(total * SR)]


def reverb(x, secs=1.6):
    n = int(secs * SR); t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-t / 0.35)
    ir = lp(ir, 5000); ir /= np.abs(ir).sum() / 40
    return np.stack([fftconvolve(x[0], ir)[:x.shape[1]], fftconvolve(x[1], ir[::-1].copy())[:x.shape[1]]])


# ---------- sound effects ----------
def whoosh(length=0.45):
    n = int(length * SR); t = np.arange(n) / SR
    x = rng.standard_normal(n); out = np.zeros(n); blk = 480
    for i in range(0, n, blk):
        f = 300 + 5000 * (i / n) ** 2
        out[i:i + blk] = bp(x[max(0, i - 4000):i + blk], f * 0.7, f * 1.3)[-len(x[i:i + blk]):]
    return out * np.sin(np.pi * t / length) ** 2 * 2.2


def click():
    n = int(0.03 * SR); t = np.arange(n) / SR
    return (hp(rng.standard_normal(n), 2500) * np.exp(-t / 0.004) + np.sin(2 * np.pi * 2200 * t) * np.exp(-t / 0.003) * 0.4)


def pop():
    n = int(0.15 * SR); t = np.arange(n) / SR
    f = 300 + 900 * np.exp(-t / 0.02)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.05)


def bell(f, d=0.6):
    n = int(d * SR); t = np.arange(n) / SR
    return sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / (d / 3 / r ** 0.5))
               for r, a in ((1, 1), (2.76, 0.4), (5.4, 0.2), (8.93, 0.1)))


def sparkle():
    out = np.zeros(int(0.6 * SR))
    for k, m in enumerate((88, 91, 95, 100)):
        b = bell(hz(m), 0.4) * 0.35; i = int(k * 0.05 * SR)
        out[i:i + len(b)] += b[:len(out) - i]
    return out


def ding():
    return bell(hz(84), 0.9) * 0.7 + bell(hz(91), 0.9) * 0.4


def cash():
    n = int(0.9 * SR); t = np.arange(n) / SR
    out = np.zeros(n)
    rattle = hp(rng.standard_normal(int(0.12 * SR)), 5000) * np.exp(-np.arange(int(0.12 * SR)) / SR / 0.03)
    out[:len(rattle)] += rattle * 0.6
    b = bell(hz(96), 0.8) * 0.6 + bell(hz(100), 0.8) * 0.5
    i = int(0.09 * SR); m = min(n - i, len(b)); out[i:i + m] += b[:m]
    return out


def sfx_track(events, total):
    buf = np.zeros((2, int(total * SR) + SR))
    for e in events:
        k, t = e['type'], e['t']
        g = e.get('gain', 1.0)
        if k == 'whoosh':
            add(buf, whoosh(), t - 0.32, 0.35 * g)        # peaks right on the cut
        elif k == 'typing':
            st = t
            while st < e['until']:
                add(buf, click(), st + rng.uniform(-0.01, 0.01), 0.35 * g * rng.uniform(0.6, 1.0), rng.uniform(-0.3, 0.3))
                st += STEP * (1 if rng.random() > 0.2 else 2)
        elif k == 'pop':
            add(buf, pop(), t, 0.45 * g)
        elif k == 'sparkle':
            add(buf, sparkle(), t, 0.35 * g, 0.2)
        elif k == 'ding':
            add(buf, ding(), t, 0.4 * g)
        elif k == 'cash':
            add(buf, cash(), t, 0.5 * g)
    return buf[:, :int(total * SR)]


def mix(events_path, out):
    ev = json.loads(open(events_path).read())
    mus = theme(ev['end_bar'])
    total = ev['duration']
    music = np.zeros((2, int(total * SR)))
    n = min(music.shape[1], mus.shape[1]); music[:, :n] = mus[:, :n]
    fade = int(0.4 * SR); music[:, -fade:] *= np.linspace(1, 0, fade)
    out_sig = 0.8 * music + sfx_track(ev.get('sfx', []), total)
    out_sig = np.tanh(out_sig / max(np.abs(out_sig).max(), 1e-9) * 1.3) * 0.89
    wavfile.write(out, SR, (out_sig.T * 32767).astype(np.int16))
    print('ok', out, f'{total:.2f}s')


if __name__ == '__main__':
    if sys.argv[1] == 'mix':
        mix(sys.argv[2], sys.argv[3])
