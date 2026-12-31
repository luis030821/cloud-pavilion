import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:cloudpavilion/util/DioUtil.dart';

/// Inicio de sesión en el navegador (OAuth + PKCE): allí funcionan las passkeys
/// del sitio. Usa el cliente OAuth que Cloudreve >= 4.20 trae para su CLI, el
/// único integrado que admite volver a 127.0.0.1.
class BrowserLogin {
  static const _clientId = '6326d2af-2fef-4a99-94da-1ee8ef0ca53f';
  // Secreto público, viene fijo en el código de Cloudreve; protege PKCE
  static const _clientSecret = 'yoFiNgbxvSCzK2Nm92T3TNaREh4qBjq4';
  static const _scope = 'openid profile email offline_access '
      'UserInfo.Write Workflow.Write Files.Write Shares.Write';

  static HttpServer? _server;

  static String _random() {
    final r = Random.secure();
    return base64Url
        .encode(List.generate(32, (_) => r.nextInt(256)))
        .replaceAll('=', '');
  }

  /// Devuelve lo mismo que el login con contraseña (`data.token`, `data.user`),
  /// o null si se canceló. [open] abre la URL de autorización.
  static Future<Map<String, dynamic>?> run(
    String siteUrl, {
    required Future<bool> Function(Uri) open,
    required String doneMessage,
  }) async {
    await _server?.close(force: true); // un intento anterior sin terminar
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    final timeout =
        Timer(const Duration(minutes: 5), () => server.close(force: true));
    try {
      final state = _random();
      final verifier = _random();
      final redirect = 'http://127.0.0.1:${server.port}/callback';
      final opened = await open(
          Uri.parse('$siteUrl/session/authorize').replace(queryParameters: {
        'response_type': 'code',
        'client_id': _clientId,
        'redirect_uri': redirect,
        'scope': _scope,
        'state': state,
        'code_challenge': base64Url
            .encode(sha256.convert(ascii.encode(verifier)).bytes)
            .replaceAll('=', ''),
        'code_challenge_method': 'S256',
      }));
      if (!opened) return null;

      String? code;
      await for (final request in server) {
        final query = request.uri.queryParameters;
        // state distinto: no es la respuesta a este intento
        final ours = request.uri.path == '/callback' && query['state'] == state;
        request.response.statusCode = ours ? 200 : 404;
        request.response.headers.contentType =
            ContentType('text', 'plain', charset: 'utf-8');
        if (ours) request.response.write(doneMessage);
        await request.response.close();
        if (ours) {
          code = query['code']; // sin código: el usuario denegó el acceso
          break;
        }
      }
      if (code == null) return null;

      final dio = Dio(BaseOptions(
          connectTimeout: DioUtil.connectTimeout,
          receiveTimeout: DioUtil.receiveTimeout));
      final token = (await dio.post('$siteUrl/api/v4/session/oauth/token',
              options: Options(contentType: Headers.formUrlEncodedContentType),
              data: {
            'grant_type': 'authorization_code',
            'client_id': _clientId,
            'client_secret': _clientSecret,
            'code': code,
            'code_verifier': verifier,
            'redirect_uri': redirect,
          }))
          .data;
      final me = (await dio.get('$siteUrl/api/v4/user/me',
              options: Options(headers: {
                'Authorization': 'Bearer ${token['access_token']}'
              })))
          .data;

      String expires(String key) => DateTime.now()
          .add(Duration(seconds: token[key] as int))
          .toIso8601String();
      return {
        'code': me['code'],
        'msg': me['msg'],
        'data': {
          'user': me['data'],
          'token': {
            'access_token': token['access_token'],
            'refresh_token': token['refresh_token'],
            'access_expires': expires('expires_in'),
            'refresh_expires': expires('refresh_token_expires_in'),
          },
        },
      };
    } finally {
      timeout.cancel();
      await server.close(force: true);
    }
  }
}
