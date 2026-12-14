"""Build a BigDogg promo Reel from screen recordings, cut to the beat of a music track.

    python3 build.py spec.json out.mp4

spec.json:
  "music": {"file": "track.mp3", "downbeats": [t0, t1, ...]}   # absolute times in the track; the
           Reel starts at downbeats[0] and scene k ends on downbeats[k+1]
  "scenes": [{"src", "in", "out", "crop": [x, y, w, h], "text", "sub",
              "hold": seconds frozen at the end, "overlay": [{"img", "x", "y"}] (fake-data patches,
              placed in source pixels), "sfx": [{"type", "t"}] (t relative to the scene)}]
  "end": {"bars": 2, "beats": [absolute beat times for the end card pulse]}

Each scene: a trimmed, re-timed clip in a big rounded window that zooms in on the cut, under a
header that slides in. The end card is animated (logo spring, CTA pill with confetti, beat pulse).
"""
import json, math, subprocess, sys, pathlib, random
from PIL import Image, ImageDraw, ImageFont

W, H, FPS = 1080, 1920, 30
TEAL, TEAL_L, GOLD, OFF = (27, 58, 75), (40, 84, 104), (201, 169, 110), (245, 243, 239)
REPO = pathlib.Path(__file__).resolve().parents[3]
FONTS = REPO / 'assets' / 'fonts'
LOGO = REPO / 'assets' / 'images' / 'logo.png'
SOUND = pathlib.Path(__file__).resolve().parents[1] / 'audio' / 'sound.py'
HEAD_Y, TOP, BOX_W, BOX_H = 165, 345, 1040, 1440


def font(size, weight='Bold'):
    return ImageFont.truetype(str(FONTS / f'PlusJakartaSans-{weight}.ttf'), size)


def wrap(d, text, f, maxw):
    out, cur = [], ''
    for w in text.split():
        t = (cur + ' ' + w).strip()
        if d.textlength(t, font=f) <= maxw:
            cur = t
        else:
            out.append(cur); cur = w
    return out + [cur]


def background(path):
    im = Image.new('RGB', (W, H), TEAL)
    px = im.load()
    for y in range(0, H, 2):                       # soft radial glow behind the window
        for x in range(0, W, 2):
            d = math.hypot((x - W / 2) / W, (y - H * 0.55) / H)
            k = max(0.0, 1 - d * 1.8)
            c = tuple(int(TEAL[i] + (TEAL_L[i] - TEAL[i]) * k) for i in range(3))
            for dx in (0, 1):
                for dy in (0, 1):
                    if x + dx < W and y + dy < H:
                        px[x + dx, y + dy] = c
    im.save(path)


def header(text, sub, path):
    im = Image.new('RGBA', (W, 180), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    f = font(62)
    lines = wrap(d, text, f, 1000)
    if len(lines) > 1:
        f = font(52); lines = wrap(d, text, f, 1000)
    y = 0
    for line in lines:
        d.text(((W - d.textlength(line, font=f)) / 2, y), line, font=f, fill=OFF)
        y += int(f.size * 1.18)
    if sub:
        fs = font(40, 'SemiBold')
        d.text(((W - d.textlength(sub, font=fs)) / 2, y + 4), sub, font=fs, fill=GOLD)
    im.save(path)


def mask(w, h, path, r=40):
    m = Image.new('L', (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), r, fill=255)
    m.save(path)


def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode:
        sys.exit(r.stderr[-3000:])


def scene(i, s, dur, work, bg):
    t0, t1, hold = s['in'], s['out'], s.get('hold', 0)
    speed = (t1 - t0) / (dur - hold)
    cx, cy, cw, ch = s['crop']
    k = min(BOX_W / cw, BOX_H / ch)
    vw, vh = int(cw * k) // 2 * 2, int(ch * k) // 2 * 2
    y0 = TOP + (BOX_H - vh) // 2
    hp, mp = work / f'head{i}.png', work / f'mask{i}.png'
    header(s['text'], s.get('sub'), hp)
    mask(vw, vh, mp)
    img = ['-framerate', str(FPS), '-loop', '1', '-i']    # still images at the video's frame rate
    inputs = [*img, str(bg), '-ss', str(t0), '-t', str(t1 - t0), '-i', s['src'], *img, str(mp), *img, str(hp)]
    parts, j, n = [f'[1:v]fps={FPS},setpts=(PTS-STARTPTS)/{speed:.5f}[s0]'], 0, 4
    for o in s.get('overlay', []):
        inputs += [*img, o['img']]
        parts.append(f'[s{j}][{n}:v]overlay={o["x"]}:{o["y"]}:shortest=1[s{j + 1}]')
        j += 1; n += 1
    ease = 'if(lt(t,0.32),1-pow(1-t/0.32,3),1)'          # ease-out over 0.32 s
    parts += [
        f'[s{j}]crop={cw}:{ch}:{cx}:{cy},scale={vw}:{vh},format=rgba,tpad=stop_mode=clone:stop_duration={hold}[v]',
        f'[2:v]scale={vw}:{vh},format=gray[mk]',
        '[v][mk]alphamerge[win]',
        f"[win]scale=w='trunc({vw}*(0.86+0.14*{ease})/2)*2':h='trunc({vh}*(0.86+0.14*{ease})/2)*2':eval=frame[winz]",
        f"[0:v][winz]overlay=x='(W-w)/2':y='{y0}+({vh}-h)/2':eval=frame:shortest=1[bgw]",
        '[3:v]format=rgba,fade=in:st=0:d=0.25:alpha=1[hd]',
        f"[bgw][hd]overlay=x=0:y='{HEAD_Y}+60*pow(1-min(t/0.3,1),3)':eval=frame,format=yuv420p,"
        f"trim=end_frame={round(dur * FPS)},setpts=PTS-STARTPTS[out]",
    ]
    out = work / f'scene{i}.mp4'
    run(['ffmpeg', '-v', 'error', '-y', *inputs, '-filter_complex', ';'.join(parts), '-map', '[out]',
         '-r', str(FPS), '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', str(out)])
    return out


# ---------- animated end card ----------
def spring(p):
    """0 -> 1 with a little overshoot."""
    if p <= 0: return 0.0
    if p >= 1: return 1.0
    return 1 - math.exp(-6 * p) * math.cos(9 * p)


def end_card(work, dur, beats, bg):
    base = Image.open(bg).convert('RGBA')
    logo = Image.open(LOGO).convert('RGBA')
    lw = 400; logo = logo.resize((lw, int(logo.height * lw / logo.width)), Image.LANCZOS)
    badge_r = 250
    badge = Image.new('RGBA', (2 * badge_r, 2 * badge_r), (0, 0, 0, 0))
    bd = ImageDraw.Draw(badge)
    bd.ellipse((0, 0, 2 * badge_r - 1, 2 * badge_r - 1), fill=OFF + (255,), outline=GOLD + (255,), width=10)
    badge.alpha_composite(logo, (badge_r - lw // 2, badge_r - logo.height // 2 + 6))
    f1, f2, f3 = font(60), font(84), font(46, 'SemiBold')
    pill_w, pill_h = 820, 170
    pill = Image.new('RGBA', (pill_w, pill_h), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pill)
    pd.rounded_rectangle((0, 0, pill_w - 1, pill_h - 1), pill_h // 2, fill=GOLD + (255,))
    txt = '30 DAGEN GRATIS'
    pd.text(((pill_w - pd.textlength(txt, font=f2)) / 2, pill_h / 2), txt, font=f2, fill=TEAL, anchor='lm')
    rnd = random.Random(3)
    conf = [dict(x=W / 2 + rnd.uniform(-200, 200), y=1230, vx=rnd.uniform(-900, 900), vy=rnd.uniform(-1700, -600),
                 rot=rnd.uniform(0, 360), vr=rnd.uniform(-700, 700), c=rnd.choice([GOLD, OFF, (120, 190, 200), GOLD]),
                 w=rnd.randint(14, 26), h=rnd.randint(8, 14)) for _ in range(90)]
    n = round(dur * FPS)
    fdir = work / 'end'; fdir.mkdir(exist_ok=True)
    for fi in range(n):
        t = fi / FPS
        im = base.copy()
        d = ImageDraw.Draw(im)
        # logo badge springs in
        s = spring(t / 0.55)
        if s > 0.02:
            pulse = 1 + 0.03 * sum(math.exp(-(t - b) / 0.12) for b in beats if 0 <= t - b < 0.6)
            sz = max(2, int(2 * badge_r * s * pulse))
            im.alpha_composite(badge.resize((sz, sz), Image.LANCZOS), ((W - sz) // 2, 560 - sz // 2))
        # tagline slides up
        p = min(max((t - 0.35) / 0.35, 0), 1)
        if p > 0:
            e = 1 - (1 - p) ** 3
            layer = Image.new('RGBA', (W, 200), (0, 0, 0, 0)); ld = ImageDraw.Draw(layer)
            for k, line in enumerate(["Boekhouden voor zzp'ers,", 'zonder gedoe']):
                ld.text(((W - ld.textlength(line, font=f1)) / 2, k * 74), line, font=f1, fill=OFF + (int(255 * e),))
            im.alpha_composite(layer, (0, int(880 + 50 * (1 - e))))
        # CTA pill pops, then pulses on every beat
        s2 = spring((t - 0.75) / 0.5)
        if s2 > 0.02:
            pulse = 1 + 0.06 * sum(math.exp(-(t - b) / 0.1) for b in beats if 0 <= t - b < 0.5 and b > 1.0)
            pw, ph = max(2, int(pill_w * s2 * pulse)), max(2, int(pill_h * s2 * pulse))
            im.alpha_composite(pill.resize((pw, ph), Image.LANCZOS), ((W - pw) // 2, 1230 - ph // 2))
        # link in bio with a bobbing arrow
        p3 = min(max((t - 1.1) / 0.3, 0), 1)
        if p3 > 0:
            a = int(255 * p3)
            label = 'link in bio'
            tw = d.textlength(label, font=f3)
            bob = 8 * math.sin(t * 2 * math.pi * 1.4)
            ax, ay = (W - tw) / 2 - 50, 1405 + bob
            d.polygon([(ax, ay - 22), (ax - 20, ay + 8), (ax + 20, ay + 8)], fill=OFF + (a,))
            d.text(((W - tw) / 2 + 10, 1395), label, font=f3, fill=OFF + (a,))
        # confetti from the pill
        tc = t - 0.8
        if tc > 0:
            for c in conf:
                x = c['x'] + c['vx'] * tc
                y = c['y'] + c['vy'] * tc + 1400 * tc * tc
                if y > H + 40 or tc > 3.2:
                    continue
                piece = Image.new('RGBA', (c['w'], c['h']), c['c'] + (int(255 * max(0, 1 - tc / 3.2)),))
                piece = piece.rotate(c['rot'] + c['vr'] * tc, expand=True)
                im.alpha_composite(piece, (int(x), int(y)))
        im.convert('RGB').save(fdir / f'{fi:04d}.png')
    out = work / 'end.mp4'
    run(['ffmpeg', '-v', 'error', '-y', '-framerate', str(FPS), '-i', str(fdir / '%04d.png'),
         '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', '-pix_fmt', 'yuv420p', str(out)])
    return out


def main(spec_path, out_path):
    spec = json.loads(pathlib.Path(spec_path).read_text())
    work = pathlib.Path(out_path).parent / 'work'; work.mkdir(exist_ok=True)
    bg = work / 'bg.png'
    if not bg.exists():
        background(bg)
    down = spec['music']['downbeats']
    start = down[0]
    cuts = [round((d - start) * FPS) / FPS for d in down]
    scenes = spec['scenes']
    parts = [scene(i, s, cuts[i + 1] - cuts[i], work, bg) for i, s in enumerate(scenes)]
    end_start = cuts[len(scenes)]
    bars = spec['end'].get('bars', 2)
    end_dur = cuts[len(scenes) + bars] - end_start
    beats = [b - start - end_start for b in spec['end']['beats']]
    parts.append(end_card(work, end_dur, beats, bg))
    lst = work / 'list.txt'
    lst.write_text(''.join(f"file '{p}'\n" for p in parts))
    silent = work / 'video.mp4'
    run(['ffmpeg', '-v', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', str(lst), '-c', 'copy', str(silent)])
    total = end_start + end_dur
    # sound effects, placed relative to each scene, plus cut whooshes and end-card pops
    sfx = [{'type': 'whoosh', 't': c, 'gain': 0.8} for c in cuts[1:len(scenes) + 1]]
    for i, s in enumerate(scenes):
        sfx += [dict(e, t=cuts[i] + e['t']) for e in s.get('sfx', [])]
    sfx += [{'type': 'pop', 't': end_start + 0.05}, {'type': 'pop', 't': end_start + 0.8},
            {'type': 'sparkle', 't': end_start + 0.82}]
    ev = work / 'events.json'
    ev.write_text(json.dumps({'duration': total, 'sfx': sfx, 'music': {
        'file': spec['music']['file'], 'start': start, 'gain': spec['music'].get('gain', 0.8)}}))
    wav = work / 'mix.wav'
    run([sys.executable, str(SOUND), 'mix', str(ev), str(wav)])
    run(['ffmpeg', '-v', 'error', '-y', '-i', str(silent), '-i', str(wav), '-map', '0:v', '-map', '1:a',
         '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-shortest', '-movflags', '+faststart', out_path])
    print('ok', out_path, f'{total:.2f}s')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
