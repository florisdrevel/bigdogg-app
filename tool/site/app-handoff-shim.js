/* BigDogg: app hand-off shim for the STATIC landing page at "/" (and 404.html).
 * Inline this as the FIRST <script> in <head>, before any CSS, fonts or analytics,
 * so URLs carrying Supabase tokens are forwarded before anything else can read them.
 * It must stay synchronous, small and dependency-free. ES5 only.
 *
 * Forwards to the Flutter shell at /app, keeping query and hash unchanged, when:
 *  1. the hash is a Flutter route ("#/login", "#/register?ref=X", "#/q/<token>", ...)
 *  2. the hash or query is an auth callback (Supabase implicit flow puts
 *     "#access_token=...&type=recovery|signup|magiclink|invite|email_change"
 *     or "#error=...&error_description=..." on the Site URL; PKCE would use "?code=")
 *  3. the page runs as an installed PWA (old installs have start_url "/")
 *  4. a remembered session exists and the visitor asked for the bare home page
 *     (this copies the GoRouter redirect in lib/main.dart: remember_me + refresh/access token)
 * Plain in-page anchors (#prijzen, #faq) never contain "/" at the start or "=", so they stay.
 */
(function (w) {
  var l = w.location, h = l.hash || '', s = l.search || '';
  var APP = '/app';
  function go(target) { try { l.replace(target); } catch (e) { l.href = target; } }

  // 1 + 2: routes and auth callbacks
  if (/^#\//.test(h) || /^#.*=/.test(h) || /[?&](code|error|error_description|token_hash)=/.test(s)) {
    return go(APP + s + h);
  }
  // Explicit "show me the marketing page" escape hatch (bigdogg.nl/?landing=1)
  if (/[?&]landing=1\b/.test(s)) return;

  // 3: installed PWA (Android/desktop display-mode, iOS navigator.standalone)
  var standalone = false;
  try {
    standalone = (w.matchMedia && w.matchMedia('(display-mode: standalone)').matches) ||
                 w.navigator.standalone === true;
  } catch (e) {}
  if (standalone) return go(APP + s + h);

  // 4: remembered session (shared_preferences web stores JSON under "flutter.<key>")
  if (!h) {
    try {
      var ls = w.localStorage;
      var remember = ls.getItem('flutter.remember_me') === 'true';
      var tok = function (k) { var v = ls.getItem('flutter.' + k); return v && v !== '""' && v !== 'null'; };
      if (remember && (tok('refresh_token') || tok('access_token'))) return go(APP + '#/dashboard');
    } catch (e) {}
  }
})(window);
