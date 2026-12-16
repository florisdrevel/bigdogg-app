#!/usr/bin/env python3
"""Static checks for web_site/: SEO head, one H1, internal links, no
third-party requests, JSON-LD, shared header/footer, page weight.
Run: python3 tool/site/check_site.py   (exit 1 on any error)"""
import html.parser, json, os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
SITE = os.path.join(ROOT, 'web_site')
WEB = os.path.join(ROOT, 'web')
# Pretty URL -> file, as routed by nginx.conf
PAGES = {
    '/': 'index.html', '/prijzen': 'prijzen.html', '/vergelijken': 'vergelijken.html',
    '/facturen-maken-zzp': 'facturen-maken-zzp.html', '/btw-aangifte-zzp': 'btw-aangifte-zzp.html',
}
OTHER_OK = {'/privacy.html', '/delete-account.html', '/manifest.json', '/favicon.ico',
            '/favicon.png', '/icons/Icon-192.png', '/app'}
errors = []

class P(html.parser.HTMLParser):
    def __init__(self):
        super().__init__(); self.tags = []; self.ids = set(); self.h1 = 0
        self.title = ''; self._t = False; self.jsonld = []; self._j = False
    def handle_starttag(self, tag, attrs):
        a = dict(attrs); self.tags.append((tag, a))
        if 'id' in a: self.ids.add(a['id'])
        if tag == 'h1': self.h1 += 1
        if tag == 'title': self._t = True
        if tag == 'script' and a.get('type') == 'application/ld+json': self._j = True; self.jsonld.append('')
    def handle_endtag(self, tag):
        if tag == 'title': self._t = False
        if tag == 'script': self._j = False
    def handle_data(self, d):
        if self._t: self.title += d
        if self._j: self.jsonld[-1] += d

def block(s, start, end):
    a = s.find(start); b = s.find(end, a)
    return s[a:b] if a >= 0 and b > a else None

files = sorted(f for f in os.listdir(SITE) if f.endswith('.html'))
css = os.path.getsize(os.path.join(SITE, 'site.css'))
fonts = sum(os.path.getsize(os.path.join(SITE, 'fonts', f)) for f in os.listdir(os.path.join(SITE, 'fonts')))
ref_header = ref_footer = None
for f in files:
    s = open(os.path.join(SITE, f), encoding='utf-8').read()
    p = P(); p.feed(s)
    meta = {a.get('name') or a.get('property'): a.get('content') for t, a in p.tags if t == 'meta'}
    links = [a for t, a in p.tags if t == 'link']
    canon = [a['href'] for a in links if a.get('rel') == 'canonical']
    if p.h1 != 1: errors.append(f'{f}: {p.h1} <h1>')
    if f != '404.html':
        if not (10 <= len(p.title) <= 60): errors.append(f'{f}: title length {len(p.title)}')
        d = meta.get('description') or ''
        if not (50 <= len(d) <= 155): errors.append(f'{f}: description length {len(d)}')
        if len(canon) != 1 or not canon[0].startswith('https://bigdogg.nl/'): errors.append(f'{f}: canonical {canon}')
        if meta.get('og:url') != (canon or [None])[0]: errors.append(f'{f}: og:url != canonical')
        if meta.get('og:image') != 'https://bigdogg.nl/og/bigdogg-1200x630.png': errors.append(f'{f}: og:image')
    else:
        if meta.get('robots') != 'noindex': errors.append('404.html: needs noindex')
    if (f == 'index.html') != bool(p.jsonld): errors.append(f'{f}: JSON-LD only on index.html')
    for j in p.jsonld:
        try: json.loads(j)
        except Exception as e: errors.append(f'{f}: JSON-LD does not parse: {e}')
    # Never a bare "€9,99" without the yearly qualifier nearby.
    text = re.sub(r'<[^>]+>', ' ', s)
    for m in re.finditer(r'€9,99', text):
        ctx = text[max(0, m.start() - 160): m.end() + 160]
        if 'jaarbetaling' not in ctx and 'per jaar' not in ctx and '119,88' not in ctx:
            errors.append(f'{f}: bare €9,99: ...{ctx.strip()[:120]}...')
    for bad in ('goedkoopste', 'slimste', 'beter dan', 'Beter dan', 'één klik indienen', 'aggregateRating'):
        if bad in s: errors.append(f'{f}: forbidden phrase "{bad}"')
    # No third-party requests: only same-origin src/href for resources.
    for t, a in p.tags:
        url = a.get('src') or (a.get('href') if t == 'link' else None) or a.get('srcset')
        if url and re.match(r'(https?:)?//', url) and not (t == 'link' and a.get('rel') == 'canonical'):
            errors.append(f'{f}: external resource <{t}> {url}')
        if t == 'a' and 'href' in a:
            h = a['href']
            if h.startswith('http'):
                if 'bigdogg.nl' in h: errors.append(f'{f}: absolute self link {h}')
                continue
            if h.startswith('mailto:'): continue
            if h.startswith('#'):
                if h[1:] not in p.ids: errors.append(f'{f}: missing anchor {h}')
                continue
            path, _, frag = h.partition('#')
            if path == '/app':
                if not frag.startswith('/'): errors.append(f'{f}: app link without route {h}')
                continue
            if path in PAGES:
                if frag:
                    q = P(); q.feed(open(os.path.join(SITE, PAGES[path]), encoding='utf-8').read())
                    if frag not in q.ids: errors.append(f'{f}: missing anchor {h}')
                continue
            if path in OTHER_OK: continue
            errors.append(f'{f}: unknown internal link {h}')
    hdr = block(s, '<header class="site-header">', '</header>')
    ftr = block(s, '<footer class="site-footer">', '</footer>')
    ref_header = ref_header or hdr; ref_footer = ref_footer or ftr
    if hdr != ref_header: errors.append(f'{f}: header differs from the other pages')
    if ftr != ref_footer: errors.append(f'{f}: footer differs from the other pages')
    size = len(s.encode()) + css + fonts
    print(f'{f:26} html {len(s.encode())/1024:5.1f} KB  + css/fonts = {size/1024:5.1f} KB  title={len(p.title)} desc={len(meta.get("description") or "")}')
    if size > 150 * 1024: errors.append(f'{f}: page weight {size} > 150 KB')
for need in ('privacy.html', 'delete-account.html', 'privacy_policy.html', 'manifest.json', 'favicon.ico'):
    if not os.path.exists(os.path.join(WEB, need)): errors.append(f'web/{need} missing')
print('\n'.join(errors) if errors else 'site checks OK')
sys.exit(1 if errors else 0)
