# Tests e2e (Android)

Necesita Docker y un emulador en inglés arrancado. Desde la raíz del repo:

    flutter build apk --debug && flutter install --debug
    cd e2e && pnpm install && pnpm test

`pnpm test` levanta un Cloudreve desechable en el puerto 5213 y lo borra al terminar.
Los tests borran los datos de la app en el emulador (cuentas incluidas).
