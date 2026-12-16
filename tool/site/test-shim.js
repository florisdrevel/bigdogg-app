// Tests the app hand-off shim that is inlined as the first <script> of the
// static pages (web_site/index.html, web_site/404.html), plus the readable
// copy in app-handoff-shim.js.   Run: node tool/site/test-shim.js
const fs = require('fs');
const path = require('path');
const root = path.join(__dirname, '..', '..');

function inlineShim(file) {
  const html = fs.readFileSync(file, 'utf8');
  const head = html.slice(0, html.indexOf('</head>'));
  const first = head.indexOf('<script');
  if (first < 0) throw new Error(file + ': no <script> in <head>');
  const open = head.indexOf('>', first) + 1;
  const tag = head.slice(first, open);
  if (/src=|type=/.test(tag)) throw new Error(file + ': first script is not the inline shim');
  const body = head.slice(open, head.indexOf('</script>', open));
  if (!/App hand-off/.test(body)) throw new Error(file + ': first script is not the hand-off shim');
  // Nothing that loads resources may come before it.
  const before = head.slice(0, first);
  if (/<link|<style|<img/i.test(before)) throw new Error(file + ': something loads before the shim');
  return body;
}

function run(src, url, opts = {}) {
  const u = new URL(url);
  let dest = null;
  const store = opts.ls || {};
  const w = {
    location: { hash: u.hash, search: u.search, replace: (t) => { dest = t; }, set href(t) { dest = t; } },
    matchMedia: () => ({ matches: !!opts.standalone }),
    navigator: { standalone: !!opts.iosStandalone },
    localStorage: opts.lsThrows
      ? { getItem: () => { throw new Error('SecurityError'); } }
      : { getItem: (k) => (k in store ? store[k] : null) },
  };
  new Function('window', src)(w);
  return dest;
}

// shared_preferences_web stores every value JSON-encoded under "flutter.<key>":
// setBool('remember_me', true) -> "true"; setString('refresh_token', 'abc') -> "\"abc\"".
const logged = { 'flutter.remember_me': 'true', 'flutter.refresh_token': '"abc"' };
const cases = [
  ['https://bigdogg.nl/', {}, null],
  ['https://bigdogg.nl/#prijzen', {}, null],
  ['https://bigdogg.nl/#functies', {}, null],
  ['https://bigdogg.nl/#faq', { ls: logged }, null],
  ['https://bigdogg.nl/?utm_source=x', {}, null],
  ['https://bigdogg.nl/#/login', {}, '/app#/login'],
  ['https://bigdogg.nl/#/', {}, '/app#/'],
  ['https://bigdogg.nl/#/register?ref=AB12C', {}, '/app#/register?ref=AB12C'],
  ['https://bigdogg.nl/#/pricing?email=a%40b.nl&token=eyJ', {}, '/app#/pricing?email=a%40b.nl&token=eyJ'],
  ['https://bigdogg.nl/#/subscription', {}, '/app#/subscription'],
  ['https://bigdogg.nl/#/payment-success?kind=subscription', {}, '/app#/payment-success?kind=subscription'],
  ['https://bigdogg.nl/#/dashboard', {}, '/app#/dashboard'],
  ['https://bigdogg.nl/#/dashboard?bank=success', {}, '/app#/dashboard?bank=success'],
  ['https://bigdogg.nl/#/dashboard?bank_error=access_denied', {}, '/app#/dashboard?bank_error=access_denied'],
  ['https://bigdogg.nl/#/onboard/9f1c', {}, '/app#/onboard/9f1c'],
  ['https://bigdogg.nl/#/accountant/portal/7a7a', {}, '/app#/accountant/portal/7a7a'],
  ['https://bigdogg.nl/#/q/uuid-1', {}, '/app#/q/uuid-1'],
  ['https://bigdogg.nl/#/admin/churn?token=x&since=2026-01-01', {}, '/app#/admin/churn?token=x&since=2026-01-01'],
  ['https://bigdogg.nl/#/transactions?tx=42', {}, '/app#/transactions?tx=42'],
  ['https://bigdogg.nl/#/reset-password', {}, '/app#/reset-password'],
  ['https://bigdogg.nl/#access_token=eyJ&expires_in=3600&refresh_token=r1&token_type=bearer&type=recovery', {}, '/app#access_token=eyJ&expires_in=3600&refresh_token=r1&token_type=bearer&type=recovery'],
  ['https://bigdogg.nl/#access_token=eyJ&type=signup', {}, '/app#access_token=eyJ&type=signup'],
  ['https://bigdogg.nl/#access_token=eyJ&type=magiclink', { ls: logged }, '/app#access_token=eyJ&type=magiclink'],
  ['https://bigdogg.nl/#error=access_denied&error_code=otp_expired&error_description=Email+link+is+invalid', {}, '/app#error=access_denied&error_code=otp_expired&error_description=Email+link+is+invalid'],
  ['https://bigdogg.nl/?code=pkce123', {}, '/app?code=pkce123'],
  ['https://bigdogg.nl/?token_hash=th&type=recovery', {}, '/app?token_hash=th&type=recovery'],
  ['https://bigdogg.nl/?error=server_error&error_description=x', {}, '/app?error=server_error&error_description=x'],
  ['https://bigdogg.nl/?landing=1#/login', {}, '/app?landing=1#/login'],
  ['https://bigdogg.nl/', { standalone: true }, '/app'],
  ['https://bigdogg.nl/#/login', { standalone: true }, '/app#/login'],
  ['https://bigdogg.nl/', { iosStandalone: true }, '/app'],
  ['https://bigdogg.nl/', { ls: logged }, '/app#/dashboard'],
  ['https://bigdogg.nl/', { ls: { 'flutter.remember_me': 'true', 'flutter.access_token': '"a"' } }, '/app#/dashboard'],
  ['https://bigdogg.nl/?landing=1', { ls: logged }, null],
  ['https://bigdogg.nl/', { ls: { 'flutter.remember_me': 'false', 'flutter.refresh_token': '"abc"' } }, null],
  ['https://bigdogg.nl/', { ls: { 'flutter.remember_me': 'true', 'flutter.refresh_token': '""' } }, null],
  ['https://bigdogg.nl/', { ls: { 'flutter.remember_me': 'true' } }, null],
  ['https://bigdogg.nl/', { lsThrows: true }, null],
  ['https://bigdogg.nl/onbekend', { ls: logged }, '/app#/dashboard'],
];

const sources = {
  'tool/site/app-handoff-shim.js': fs.readFileSync(path.join(__dirname, 'app-handoff-shim.js'), 'utf8'),
  'web_site/index.html': inlineShim(path.join(root, 'web_site', 'index.html')),
  'web_site/404.html': inlineShim(path.join(root, 'web_site', '404.html')),
};
let fail = 0, total = 0;
for (const [name, src] of Object.entries(sources)) {
  for (const [url, opts, want] of cases) {
    total++;
    const got = run(src, url, opts);
    if (got !== want) { fail++; console.log(`FAIL ${name} ${url} ${JSON.stringify(opts)} -> ${got} (want ${want})`); }
  }
}
console.log(fail ? `${fail} of ${total} failed` : `all ${total} passed (${cases.length} cases x ${Object.keys(sources).length} copies)`);
process.exit(fail ? 1 : 0);
