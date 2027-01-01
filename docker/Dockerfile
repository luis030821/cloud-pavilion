# Build context is the output of `flutter build web` (build/web).
# The RUN steps stay on the builder's platform, so multi-arch builds need no emulation.
FROM --platform=$BUILDPLATFORM nginx:1.29-alpine AS files
# Flutter file names are not hashed, so make browsers revalidate after each release.
RUN mkdir -p /out/conf.d && echo 'add_header Cache-Control no-cache;' > /out/conf.d/cache.conf
# No framing (clickjacking), no MIME sniffing, no address leaked to other sites.
RUN printf '%s\n' 'add_header X-Frame-Options DENY always;' \
    "add_header Content-Security-Policy \"frame-ancestors 'none'\" always;" \
    'add_header X-Content-Type-Options nosniff always;' \
    'add_header Referrer-Policy no-referrer always;' \
    > /out/conf.d/security.conf
RUN printf '%s\n' 'gzip on;' 'gzip_comp_level 6;' 'gzip_vary on;' 'gzip_proxied any;' \
    'gzip_types text/css application/javascript application/json application/wasm font/ttf font/otf;' \
    > /out/conf.d/gzip.conf
COPY . /out/html
# Fails the build if the context is not a compiled web app.
RUN test -f /out/html/main.dart.js && test -f /out/html/flutter_bootstrap.js

FROM nginx:1.29-alpine
COPY --from=files /out/conf.d /etc/nginx/conf.d
COPY --from=files /out/html /usr/share/nginx/html
# The app reads config.json at runtime; the nginx entrypoint writes it from API_URL on every start.
COPY --chmod=755 <<'EOF' /docker-entrypoint.d/40-config.sh
#!/bin/sh
printf '{"apiUrl":"%s"}\n' "$API_URL" > /usr/share/nginx/html/config.json
EOF
