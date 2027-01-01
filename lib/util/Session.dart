// ignore_for_file: file_names
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'ExternalOpener.dart';
import 'SpUtils.dart';
import 'TokenManager.dart';

/// Olvida la sesión de una cuenta en este dispositivo: borra sus tokens y copias
/// de archivos, y revoca el refresh token en el servidor.
///
/// La revocación y el borrado de copias siguen en segundo plano: sin red, cerrar
/// sesión no debe esperar.
Future<void> endSession(String siteUrl, String userName) async {
  final current = await SpUtils.getString('CurrentBaseUrl') == siteUrl &&
      await SpUtils.getString('currentUserName') == userName;
  var refresh = (await TokenManager.readSnapshot(siteUrl, userName))?[
      'refresh_token'];
  if (current) {
    await SpUtils.setBool('isLogin', false);
    final active = await TokenManager.getRefreshToken('$siteUrl/');
    if (active.isNotEmpty) refresh = active;
    await TokenManager.clear();
  }
  await TokenManager.deleteSnapshot(siteUrl, userName);
  // Versiones antiguas guardaban el token dentro de la lista de cuentas
  final accounts = await SpUtils.getStringList('accounts');
  await SpUtils.setStringList('accounts', [
    for (final raw in accounts) _withoutToken(raw, siteUrl, userName),
  ]);
  if (refresh is String && refresh.isNotEmpty) {
    unawaited(_revoke(siteUrl, refresh));
  }
  unawaited(removeLocalCopies('$siteUrl|$userName'));
}

String _withoutToken(String raw, String siteUrl, String userName) {
  final account = jsonDecode(raw) as Map<String, dynamic>;
  if (account['siteUrl'] != siteUrl || account['userName'] != userName) {
    return raw;
  }
  final token = account.remove('token');
  return token == null ? raw : jsonEncode(account);
}

Future<void> _revoke(String siteUrl, String refreshToken) async {
  try {
    await Dio(BaseOptions(
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 10),
            followRedirects: false))
        .delete('$siteUrl/api/v4/session/token',
            data: {'refresh_token': refreshToken});
  } catch (_) {
    // shortcut: sin reintento; el token caduca solo. Encolar si hace falta
  }
}
