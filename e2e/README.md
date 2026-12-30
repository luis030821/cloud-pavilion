# Tests e2e (Android)

Con un emulador en inglés arrancado, desde la raíz del repo:

    flutter build apk --debug && flutter install --debug
    cd e2e && pnpm install && pnpm test
