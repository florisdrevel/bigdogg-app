"""BigDogg Reel sound: the house theme (original, synthesized here, free to use) and sound effects.

The theme is a swing jazz loop at 100 BPM (one bar = 2.4 s): a ii-V-I-VI in F with walking upright
bass, ride cymbal and brushes, piano comping in the Charleston rhythm and a vibraphone hook. Every Reel uses the same theme so it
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
rng = np.random.default_rng(7)   # fixed seed: the theme sounds identical every time


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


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


# ---------- instruments (jazz trio + vibes) ----------
def swing_t(bar, beat):
    """Time of a position in beats (0, 0.5, 1, ...); off-beat eighths swing to the triplet."""
    whole = int(beat); frac = beat - whole
    return bar * BAR + (whole + (2 / 3 if abs(frac - 0.5) < 1e-6 else frac)) * BEAT


def upright(m, dur=0.5):
    n = int((dur + 0.3) * SR); t = np.arange(n) / SR
    f = hz(m) * (1 + 0.02 * np.exp(-t / 0.015))              # finger thump bends in
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.45 * np.sin(2 * ph) * np.exp(-t / 0.12) + 0.2 * np.sin(3 * ph) * np.exp(-t / 0.06)
    x = lp(x, 1400)
    return np.tanh(1.3 * x) * np.exp(-t / 0.42) * np.clip(t / 0.004, 0, 1)


def ride(bell_=0.25):
    n = int(1.2 * SR); t = np.arange(n) / SR
    parts = sum(np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) for f in (3120, 4370, 5230, 6650, 7890, 9310))
    wash = hp(rng.standard_normal(n), 5500, 2)
    tip = hp(rng.standard_normal(n), 3000) * np.exp(-t / 0.006)
    return (0.25 * parts * bell_ + 0.35 * wash) * np.exp(-t / 0.45) + 0.6 * tip


def chick():
    n = int(0.08 * SR); t = np.arange(n) / SR
    return bp(rng.standard_normal(n), 3000, 9000) * np.exp(-t / 0.015)


def brush(length):
    n = int(length * SR); t = np.arange(n) / SR
    x = bp(rng.standard_normal(n), 1800, 7000)
    return x * np.sin(np.pi * t / length) ** 1.5


def soft_kick():
    n = int(0.25 * SR); t = np.arange(n) / SR
    return np.sin(2 * np.pi * np.cumsum(55 + 40 * np.exp(-t / 0.02)) / SR) * np.exp(-t / 0.15)


def piano(notes, dur=0.35, vel=1.0):
    n = int((dur + 1.2) * SR); t = np.arange(n) / SR
    x = np.zeros(n)
    for m in notes:
        f = hz(m)
        for h, a in ((1, 1.0), (2, 0.5), (3, 0.28), (4, 0.16), (5, 0.08), (6, 0.05)):
            fh = f * h * (1 + 0.0004 * h * h)                 # slight string inharmonicity
            x += a * np.sin(2 * np.pi * fh * t) * np.exp(-t / (1.1 / h ** 0.7))
    hammer = bp(rng.standard_normal(n), 800, 4000) * np.exp(-t / 0.008) * 0.3
    damp = np.where(t < dur, 1.0, np.exp(-(t - dur) / 0.12))  # key released: damper falls
    return lp((x / len(notes) + hammer) * damp, 4500) * vel


def vibes(m, dur=0.6):
    n = int((dur + 1.4) * SR); t = np.arange(n) / SR
    f = hz(m)
    x = np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * 4 * f * t) * np.exp(-t / 0.15) \
        + 0.08 * np.sin(2 * np.pi * 10 * f * t) * np.exp(-t / 0.03)
    trem = 1 - 0.35 * (0.5 + 0.5 * np.sin(2 * np.pi * 5.5 * t))   # motor-driven tremolo
    decay = np.exp(-t / 1.1) * np.where(t < dur, 1.0, np.exp(-(t - dur) / 0.35))
    return x * trem * decay * np.clip(t / 0.002, 0, 1)


# ---------- the theme: ii-V-I-VI in F, swing at 100 BPM ----------
COMP = [[58, 62, 65, 69], [58, 64, 69, 74], [57, 60, 64, 67], [60, 63, 66, 69]]   # Gm9 C13 Fmaj9 D7b9
WALK = [[43, 45, 46, 47], [48, 50, 51, 52], [41, 45, 48, 49], [50, 45, 42, 44]]
CHARLESTON = [(0, 0.9), (1.5, 0.7), (3, 0.5)]                    # beat, velocity
MELODY = [
    [(0, 74, 0.4), (0.5, 77, 0.4), (1, 81, 1.4), (2.5, 79, 0.4), (3, 77, 0.8)],
    [(0, 76, 1.3), (1.5, 74, 0.4), (2, 76, 0.6), (3, 79, 0.8)],
    [(0, 81, 1.6), (2.5, 79, 0.4), (3, 76, 0.4), (3.5, 72, 0.6)],
    [(0, 75, 0.4), (0.5, 74, 0.4), (1, 72, 0.6), (2, 69, 1.8)],
]


def theme(end_bar, tail=2.4):
    """Bars 0..end_bar swing; a final Fmaj9 hit lands on bar end_bar+1, then rings out."""
    hit_t = (end_bar + 1) * BAR
    total = hit_t + tail
    buf = np.zeros((2, int(total * SR) + 2 * SR))
    R, Rb, C, K = ride(0.2), ride(0.45), chick(), soft_kick()
    for b in range(end_bar + 1):
        c = b % 4
        # ride: ding, ding-da, ding, ding-da (the swing pattern), chick on 2 and 4
        for bt, g in ((0, 0.30), (1, 0.34), (1.5, 0.2), (2, 0.30), (3, 0.34), (3.5, 0.2)):
            add(buf, Rb if bt == 0 and c == 0 else R, swing_t(b, bt), g, 0.35)
        for bt in (1, 3):
            add(buf, C, swing_t(b, bt), 0.25, -0.2)
        for bt in range(4):
            add(buf, K, swing_t(b, bt), 0.12)
            add(buf, brush(BEAT * 0.9), swing_t(b, bt), 0.045, -0.3)
        for bt, m in enumerate(WALK[c]):
            add(buf, upright(m, BEAT * 0.9), swing_t(b, bt), 0.75, -0.05)
        for bt, v in CHARLESTON:
            add(buf, piano(COMP[c], 0.3 if bt else 0.5, v), swing_t(b, bt), 0.42, -0.25)
        for bt, m, d in MELODY[c]:
            add(buf, vibes(m, d * BEAT), swing_t(b, bt), 0.3, 0.2)
    # the button: Fmaj9 with low F, a soft cymbal swell and a high vibes F
    add(buf, upright(29, 2.0), hit_t, 0.9)
    add(buf, piano([45, 57, 60, 64, 67, 69], 2.0, 1.0), hit_t, 0.6)
    add(buf, vibes(89, 1.6), hit_t, 0.25, 0.2)
    add(buf, vibes(84, 1.6), hit_t + 0.02, 0.2, 0.2)
    add(buf, ride(0.6), hit_t, 0.4, 0.35)
    add(buf, K, hit_t, 0.25)
    buf = buf + 0.18 * reverb(buf)
    buf = np.stack([hp(buf[0], 40), hp(buf[1], 40)])
    return buf[:, :int(total * SR)]


def reverb(x, secs=1.8):
    n = int(secs * SR); t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-t / 0.4)
    ir = lp(ir, 4500); ir /= np.abs(ir).sum() / 40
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
            add(buf, whoosh(), t - 0.32, 0.22 * g)        # peaks right on the cut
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


def load_track(path, start, dur):
    """Decode a section of a music file (any format ffmpeg reads) to float stereo at SR."""
    import subprocess
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(start), '-t', str(dur), '-i', path,
                          '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).T.copy()


def mix(events_path, out):
    """events: duration, sfx, and either music {file, start, gain} or end_bar for the built-in theme."""
    ev = json.loads(open(events_path).read())
    total = ev['duration']
    music = np.zeros((2, int(total * SR)))
    if 'music' in ev:
        m = ev['music']
        mus = load_track(m['file'], m['start'], total)
        mus = mus / max(np.abs(mus).max(), 1e-9) * m.get('gain', 0.8)
        fin = int(0.02 * SR); mus[:, :fin] *= np.linspace(0, 1, fin)
    else:
        mus = 0.8 * theme(ev['end_bar'])
    n = min(music.shape[1], mus.shape[1]); music[:, :n] = mus[:, :n]
    fade = int(1.2 * SR); music[:, -fade:] *= np.linspace(1, 0, fade) ** 1.5
    out_sig = music + sfx_track(ev.get('sfx', []), total)
    a = np.abs(out_sig)                               # soft limiter: peaks above 0.7 squeeze under 0.89
    out_sig = np.where(a > 0.7, np.sign(out_sig) * (0.7 + 0.19 * np.tanh((a - 0.7) / 0.19)), out_sig)
    wavfile.write(out, SR, (np.clip(out_sig, -1, 1).T * 32767).astype(np.int16))
    print('ok', out, f'{total:.2f}s')


if __name__ == '__main__':
    if sys.argv[1] == 'mix':
        mix(sys.argv[2], sys.argv[3])
