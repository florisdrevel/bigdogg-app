// Renders a carousel post (post.json) to 1080x1350 PNG slides.
// Usage: node marketing/instagram/render.js marketing/instagram/posts/<post-dir>
// Output: <post-dir>/out/slide-N.jpg (git-ignored)
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const ROOT = path.resolve(__dirname, '..', '..');
const font = (w, f) =>
  `@font-face{font-family:J;src:url(file://${ROOT}/assets/fonts/PlusJakartaSans-${f}.ttf);font-weight:${w}}`;
const esc = (s = '') =>
  String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
// *word* in a title renders in gold.
const hi = (s = '') => esc(s).replace(/\*(.+?)\*/g, '<em>$1</em>');

const CSS = `${font(400, 'Regular')}${font(500, 'Medium')}${font(600, 'SemiBold')}${font(700, 'Bold')}
*{margin:0;box-sizing:border-box}body{font-family:J}
.s{width:1080px;height:1350px;padding:110px 96px 150px;position:relative;display:flex;flex-direction:column;overflow:hidden}
.dark{background:#1B3A4B;color:#F5F3EF}.light{background:#F5F3EF;color:#1B3A4B}
.tag{font-weight:600;font-size:30px;letter-spacing:.12em;text-transform:uppercase;color:#C9A96E}.light .tag{color:#AA8A52}
h1{font-weight:700;font-size:100px;line-height:1.04;letter-spacing:-.02em;margin-top:40px}
em{font-style:normal;color:#C9A96E}.light em{color:#AA8A52}
h2{font-weight:700;font-size:72px;line-height:1.08;letter-spacing:-.015em;margin:28px 0 56px}
.sub{font-size:40px;line-height:1.4;margin-top:48px;max-width:840px}.dark .sub{color:#B8D4E0}.light .sub{color:#4A6572}
.item{display:flex;gap:36px;align-items:flex-start;padding:32px 0;border-top:2px solid #E2DDD6}.item:last-of-type{border-bottom:2px solid #E2DDD6}
.n{flex:none;min-width:76px;height:76px;padding:0 14px;border-radius:38px;background:#1B3A4B;color:#F5F3EF;font-weight:700;font-size:32px;display:flex;align-items:center;justify-content:center}
.t b{display:block;font-weight:700;font-size:42px;line-height:1.2}.t span{display:block;font-size:32px;line-height:1.4;color:#4A6572;margin-top:8px}
.body{font-size:44px;line-height:1.45}.body p+p{margin-top:32px}
.foot{position:absolute;left:96px;right:96px;bottom:70px;display:flex;justify-content:space-between;font-size:28px;font-weight:600}
.dark .foot{color:#6BA3BC}.light .foot{color:#8FA8B4}
.logo{position:absolute;right:-60px;bottom:120px;width:640px;opacity:.10}
.cta{margin-top:auto;margin-bottom:10px;background:#C9A96E;color:#0D2535;border-radius:28px;padding:44px 52px}
.cta b{display:block;font-size:52px;font-weight:700}.cta span{display:block;font-size:34px;margin-top:10px;font-weight:500}
.tick{list-style:none;padding:0;margin-top:56px}.tick li{font-size:44px;line-height:1.3;padding:16px 0 16px 72px;position:relative}
.tick li:before{content:"✓";position:absolute;left:0;color:#C9A96E;font-weight:700}`;

function slide(s, i, n) {
  const theme = s.theme || (s.type === 'list' || s.type === 'text' ? 'light' : 'dark');
  const tag = s.tag ? `<div class="tag">${esc(s.tag)}</div>` : '';
  let inner;
  if (s.type === 'cover') {
    inner = `${tag}<h1>${hi(s.title)}</h1>${s.sub ? `<p class="sub">${esc(s.sub)}</p>` : ''}
      <img class="logo" src="file://${ROOT}/assets/images/logo.png">`;
  } else if (s.type === 'list') {
    inner = `${tag}<h2>${hi(s.title)}</h2>` + s.items.map((it) =>
      `<div class="item"><div class="n">${esc(it.n)}</div><div class="t"><b>${esc(it.title)}</b>` +
      `${it.detail ? `<span>${esc(it.detail)}</span>` : ''}</div></div>`).join('');
  } else if (s.type === 'text') {
    inner = `${tag}<h2>${hi(s.title)}</h2><div class="body">${s.paragraphs.map((p) => `<p>${esc(p)}</p>`).join('')}</div>`;
  } else if (s.type === 'cta') {
    inner = `${tag}<h1 style="font-size:88px">${hi(s.title)}</h1>
      <ul class="tick">${(s.ticks || []).map((t) => `<li>${esc(t)}</li>`).join('')}</ul>
      <div class="cta"><b>${esc(s.button || '30 dagen gratis proberen')}</b>` +
      `<span>${esc(s.buttonSub || 'Geen creditcard nodig · link in bio')}</span></div>`;
  } else {
    throw new Error(`Unknown slide type: ${s.type}`);
  }
  return `<section class="s ${theme}">${inner}<div class="foot"><span>BigDogg</span><span>${i + 1}/${n}</span></div></section>`;
}

(async () => {
  if (!process.argv[2]) {
    console.error('Usage: node render.js <post-dir>');
    process.exit(1);
  }
  const dir = path.resolve(process.argv[2]);
  const post = JSON.parse(fs.readFileSync(path.join(dir, 'post.json'), 'utf8'));
  const n = post.slides.length;
  const html = `<!DOCTYPE html><html><head><meta charset="utf-8"><style>${CSS}</style></head>` +
    `<body>${post.slides.map((s, i) => slide(s, i, n)).join('')}</body></html>`;
  const out = path.join(dir, 'out');
  fs.mkdirSync(out, { recursive: true });
  fs.writeFileSync(path.join(out, 'slides.html'), html);

  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1080, height: 1350 } });
  await page.goto('file://' + path.join(out, 'slides.html'));
  await page.evaluate(() => document.fonts.ready);
  const els = await page.$$('section');
  let problems = 0;
  for (let i = 0; i < els.length; i++) {
    // Content taller than the slide gets clipped: report it so the text can be shortened.
    if (await els[i].evaluate((el) => el.scrollHeight > el.clientHeight)) {
      console.warn(`slide ${i + 1}: text overflows the slide, shorten it`);
      problems++;
    }
    // Instagram only accepts JPEG for feed images.
    await els[i].screenshot({ path: path.join(out, `slide-${i + 1}.jpg`), type: 'jpeg', quality: 92 });
  }
  await browser.close();
  console.log(`${els.length} slides -> ${out}`);
  process.exit(problems ? 2 : 0);
})();
