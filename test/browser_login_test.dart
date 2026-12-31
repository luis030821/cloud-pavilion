import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/BrowserLogin.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ignora un state ajeno, canjea el código con PKCE y devuelve la sesión',
      () async {
    final site = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => site.close(force: true));
    late Map<String, String> form;
    site.listen((request) async {
      final Object body;
      if (request.uri.path == '/api/v4/session/oauth/token') {
        form = Uri.splitQueryString(await utf8.decodeStream(request));
        body = {
          'access_token': 'a',
          'refresh_token': 'r',
          'expires_in': 3600,
          'refresh_token_expires_in': 7200,
        };
      } else {
        expect(request.headers.value('authorization'), 'Bearer a');
        body = {
          'code': 0,
          'data': {'id': 'x', 'email': 'a@b.c'}
        };
      }
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(body));
      await request.response.close();
    });

    late String challenge;
    final result = await BrowserLogin.run(
      'http://127.0.0.1:${site.port}',
      doneMessage: 'ok',
      open: (url) async {
        final query = url.queryParameters;
        challenge = query['code_challenge']!;
        final back = Uri.parse(query['redirect_uri']!);
        Future<void> visit(String code, String state) async {
          final request = await HttpClient().getUrl(
              back.replace(queryParameters: {'code': code, 'state': state}));
          await (await request.close()).drain<void>();
        }

        // sin await: run() empieza a escuchar cuando open termina
        visit('ajeno', 'otro').then((_) => visit('bueno', query['state']!));
        return true;
      },
    );

    expect(form['code'], 'bueno');
    expect(
        base64Url
            .encode(sha256.convert(ascii.encode(form['code_verifier']!)).bytes)
            .replaceAll('=', ''),
        challenge);
    expect(result!['data']['user']['email'], 'a@b.c');
    expect(result['data']['token']['refresh_token'], 'r');
  });
}
