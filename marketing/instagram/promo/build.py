"""Build a BigDogg promo Reel from screen recordings.

Each scene: trim a source recording, speed it up, hide private data (blur boxes, overlays),
crop the interesting part, and place it in a rounded window under a header text on the
brand background. Ends with a logo card. Output: 1080x1920, 30 fps, H.264 + silent AAC.
"""
import json, subprocess, sys, pathlib
from PIL import Image, ImageDraw, ImageFont

W, H = 1080, 1920
TEAL, GOLD, OFF = (27, 58, 75), (201, 169, 110), (245, 243, 239)
FONTS = pathlib.Path('/home/user/bigdogg-app/assets/fonts')
LOGO = '/home/user/bigdogg-app/assets/images/logo.png'
TOP, BOX_W, BOX_H = 520, 960, 1060   # content window: below the header, inside the safe zone


def font(size, weight='Bold'):
    return ImageFont.truetype(str(FONTS / f'PlusJakartaSans-{weight}.ttf'), size)


def wrap(draw, text, f, maxw):
    words, lines, cur = text.split(), [], ''
    for w in words:
        t = (cur + ' ' + w).strip()
        if draw.textlength(t, font=f) <= maxw:
            cur = t
        else:
            lines.append(cur); cur = w
    lines.append(cur)
    return lines


def header_png(text, path, sub=None):
    im = Image.new('RGB', (W, H), TEAL)
    d = ImageDraw.Draw(im)
    f = font(68)
    y = 250
    for line in wrap(d, text, f, 900):
        d.text(((W - d.textlength(line, font=f)) / 2, y), line, font=f, fill=OFF)
        y += 84
    if sub:
        fs = font(44, 'SemiBold')
        d.text(((W - d.textlength(sub, font=fs)) / 2, y + 6), sub, font=fs, fill=GOLD)
    im.save(path)


def mask_png(w, h, path, r=36):
    m = Image.new('L', (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), r, fill=255)
    m.save(path)


def end_card(path, lines):
    im = Image.new('RGB', (W, H), OFF)
    d = ImageDraw.Draw(im)
    logo = Image.open(LOGO).convert('RGBA')
    lw = 520
    logo = logo.resize((lw, int(logo.height * lw / logo.width)), Image.LANCZOS)
    im.paste(logo, ((W - lw) // 2, 330), logo)
    y = 330 + logo.height + 60
    for text, size, weight, color in lines:
        f = font(size, weight)
        for line in wrap(d, text, f, 900):
            d.text(((W - d.textlength(line, font=f)) / 2, y), line, font=f, fill=color)
            y += int(size * 1.25)
        y += 24
    im.save(path)


def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode:
        sys.exit(r.stderr[-3000:])


def scene(i, s, work):
    src, t0, t1, speed = s['src'], s['in'], s['out'], s.get('speed', 1)
    cx, cy, cw, ch = s['crop']
    scale = min(BOX_W / cw, BOX_H / ch)
    vw, vh = int(cw * scale) // 2 * 2, int(ch * scale) // 2 * 2
    x, y = (W - vw) // 2, TOP + (BOX_H - vh) // 2
    bg, mask = work / f'bg{i}.png', work / f'mask{i}.png'
    header_png(s['text'], bg, s.get('sub'))
    mask_png(vw, vh, mask)
    inputs = ['-loop', '1', '-i', str(bg), '-ss', str(t0), '-t', str(t1 - t0), '-i', src,
              '-loop', '1', '-i', str(mask)]
    parts, j = [f'[1:v]fps=30,setpts=(PTS-STARTPTS)/{speed}[s0]'], 0
    for bx, by, bw, bh in s.get('blur', []):          # boxes in source pixels
        parts.append(f'[s{j}]split[m{j}][c{j}];[c{j}]crop={bw}:{bh}:{bx}:{by},boxblur=22:4[b{j}];'
                     f'[m{j}][b{j}]overlay={bx}:{by}[s{j + 1}]')
        j += 1
    n = 3
    for o in s.get('overlay', []):                     # images pasted over source pixels
        inputs += ['-loop', '1', '-i', o['img']]
        parts.append(f'[s{j}][{n}:v]overlay={o["x"]}:{o["y"]}:shortest=1[s{j + 1}]')
        j += 1; n += 1
    hold = s.get('hold', 0)
    dur = (t1 - t0) / speed + hold
    parts.append(f'[s{j}]crop={cw}:{ch}:{cx}:{cy},scale={vw}:{vh},format=rgba,'
                 f'tpad=stop_mode=clone:stop_duration={hold}[v]')
    parts.append(f'[2:v]scale={vw}:{vh},format=gray[mk];[v][mk]alphamerge[win]')
    parts.append(f'[0:v][win]overlay={x}:{y}:shortest=1,format=yuv420p,trim=duration={dur:.3f}[out]')
    graph = ';'.join(parts)
    out = work / f'scene{i}.mp4'
    run(['ffmpeg', '-v', 'error', '-y', *inputs, '-filter_complex', graph, '-map', '[out]',
         '-r', '30', '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', str(out)])
    return out


def main(spec_path, out_path):
    spec = json.loads(pathlib.Path(spec_path).read_text())
    work = pathlib.Path(out_path).parent / 'work'
    work.mkdir(exist_ok=True)
    parts = [scene(i, s, work) for i, s in enumerate(spec['scenes'])]
    card = work / 'end.png'
    end_card(card, [(l['text'], l['size'], l.get('weight', 'Bold'), tuple(l['color'])) for l in spec['end']['lines']])
    endmp4 = work / 'end.mp4'
    run(['ffmpeg', '-v', 'error', '-y', '-loop', '1', '-i', str(card), '-t', str(spec['end']['seconds']),
         '-r', '30', '-vf', 'format=yuv420p', '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', str(endmp4)])
    lst = work / 'list.txt'
    lst.write_text(''.join(f"file '{p}'\n" for p in parts + [endmp4]))
    run(['ffmpeg', '-v', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', str(lst),
         '-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo', '-shortest', '-c:v', 'copy',
         '-c:a', 'aac', '-b:a', '128k', '-movflags', '+faststart', out_path])
    print('ok', out_path)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
