# Build context is the output of `flutter build web` (build/web).
FROM nginx:1.29-alpine
# Flutter file names are not hashed, so make browsers revalidate after each release.
RUN echo 'add_header Cache-Control no-cache;' > /etc/nginx/conf.d/cache.conf
COPY . /usr/share/nginx/html
# Fails the build if the context is not a compiled web app.
RUN test -f /usr/share/nginx/html/main.dart.js && test -f /usr/share/nginx/html/flutter_bootstrap.js
