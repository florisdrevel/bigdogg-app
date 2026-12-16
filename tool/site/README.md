# Static website (web_site/) checks

The public site at https://bigdogg.nl/ is plain HTML in `web_site/`. The
Flutter app is served at `/app` (see `nginx.conf` and `Dockerfile`).

- `node tool/site/test-shim.js` tests the app hand-off script that is
  inlined as the first `<script>` in `web_site/index.html` and
  `web_site/404.html` (and the readable copy `app-handoff-shim.js`). If you
  change the shim, change it in both HTML files and in the readable copy.
- `python3 tool/site/check_site.py` checks titles, descriptions, canonical
  and OG tags, one H1 per page, internal links, no third-party requests,
  shared header/footer and page weight.

When you edit `web_site/site.css`, bump `?v=` in the `<link>` of every page
(it is cached for a day). When prices or competitor data change, update
the pages, the "gecontroleerd op" date and `web/sitemap.xml` lastmod.
