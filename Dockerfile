# ── Stage 1: build the Flutter web app ───────────────────────────
# cirruslabs/flutter ships Flutter SDK + Dart preinstalled.
# Pinning to stable so the toolchain matches what we use locally.
FROM ghcr.io/cirruslabs/flutter:stable AS build
WORKDIR /app

# Pub deps in their own layer so a code-only change keeps this cached.
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

# Now the source tree (lib/, web/, assets/, fonts/, etc.).
COPY . .

# Icon tree-shaking is ON: lib/ only uses const Icons.* (no IconData built
# from runtime code points), so MaterialIcons shrinks from 1.6 MB to ~23 KB.
# If a build ever fails with "cannot tree shake icons", either make that
# IconData const or put --no-tree-shake-icons back.
RUN flutter build web --release

# The Flutter shell moves from "/" to "/app" (nginx.conf). It keeps
# <base href="/">, so no asset URL changes. As app.html it must not compete
# with the static homepage in search: noindex, no canonical, no JSON-LD.
# The grep checks fail the build if web/index.html ever changes shape.
RUN set -eu; cd build/web; \
    mv index.html app.html; \
    sed -i 's|<meta name="robots" content="[^"]*">|<meta name="robots" content="noindex">|' app.html; \
    sed -i '/<link rel="canonical"/d' app.html; \
    sed -i '/<script type="application\/ld+json">/,/<\/script>/d' app.html; \
    grep -q '<meta name="robots" content="noindex">' app.html; \
    if grep -q -e 'application/ld+json' -e 'rel="canonical"' app.html; then \
        echo "app.html still has JSON-LD or a canonical link" >&2; exit 1; fi; \
    grep -q 'flutter_bootstrap.js' app.html; \
    grep -q '<base href="/">' app.html

# ── Stage 2: serve with nginx ────────────────────────────────────
FROM nginx:alpine
COPY --from=build /app/build/web /usr/share/nginx/html
# Static Dutch website (plain HTML/CSS, no build step) at "/", next to the
# Flutter files. Its index.html replaces nothing: Flutter's is app.html now.
COPY web_site/ /usr/share/nginx/html/
COPY nginx.conf /etc/nginx/conf.d/default.conf
EXPOSE 8080
CMD ["nginx", "-g", "daemon off;"]
