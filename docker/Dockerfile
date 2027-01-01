# Build context is the output of `flutter build web` (build/web).
FROM nginx:1.29-alpine
# Flutter file names are not hashed, so make browsers revalidate after each release.
RUN echo 'add_header Cache-Control no-cache;' > /etc/nginx/conf.d/cache.conf
RUN printf '%s\n' 'gzip on;' 'gzip_comp_level 6;' 'gzip_vary on;' 'gzip_proxied any;' \
    'gzip_types text/css application/javascript application/json application/wasm font/ttf font/otf;' \
    > /etc/nginx/conf.d/gzip.conf
COPY . /usr/share/nginx/html
# The app reads config.json at runtime; the nginx entrypoint writes it from API_URL on every start.
COPY --chmod=755 <<'EOF' /docker-entrypoint.d/40-config.sh
#!/bin/sh
printf '{"apiUrl":"%s"}\n' "$API_URL" > /usr/share/nginx/html/config.json
EOF
# Fails the build if the context is not a compiled web app.
RUN test -f /usr/share/nginx/html/main.dart.js && test -f /usr/share/nginx/html/flutter_bootstrap.js
