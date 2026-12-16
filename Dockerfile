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

# ── Stage 2: serve with nginx ────────────────────────────────────
FROM nginx:alpine
COPY --from=build /app/build/web /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf
EXPOSE 8080
CMD ["nginx", "-g", "daemon off;"]
