// Fuera de web nunca se usa: el autofill nativo funciona con TextField
export 'native_input_stub.dart'
    if (dart.library.js_interop) 'native_input_web.dart';
