import 'dart:convert';
import 'dart:typed_data';

import 'package:cloudpavilion/exception/BusinessException.dart';
import 'package:cloudpavilion/util/DioUtil.dart';
import 'package:dio/dio.dart';

class AuthApi {
  // 查询用户刚输入（尚未登录）的站点。不走 DioUtil：它固定用 CurrentBaseUrl
  // 作基础地址并携带当前账号的 token，两者都不该用在别的站点上
  static Future<dynamic> _siteGet(String siteUrl, String path) async {
    final response = await Dio(BaseOptions(
            connectTimeout: DioUtil.connectTimeout,
            receiveTimeout: DioUtil.receiveTimeout))
        .get('$siteUrl/api/v4/site/$path');
    final error = BusinessException.fromBody(response.data);
    if (error != null) throw error;
    return response.data['data'];
  }

  // 站点配置（V4）：basic 段含 title / captcha_type，login 段含 login_captcha
  static Future<dynamic> getConfig(String siteUrl, [String section = 'basic']) =>
      _siteGet(siteUrl, 'config/$section');

  // 不带 token 的 POST：注册 / 找回密码是公开路由，且不能把当前账号的
  // 凭证带到另一个站点；返回完整响应体（code 0=成功，203=需邮件激活等）
  static Future<dynamic> _sitePost(
      String siteUrl, String path, Map<String, dynamic> data) async {
    final response = await Dio(BaseOptions(
            connectTimeout: DioUtil.connectTimeout,
            receiveTimeout: DioUtil.receiveTimeout))
        .post('$siteUrl$path', data: data);
    return response.data;
  }

  // 注册（V4）：code 0=已创建并激活，203=激活邮件已发送，40032=邮箱已占用
  static Future<dynamic> register(String siteUrl, String email, String password,
      {String? captcha, String? ticket, String language = ''}) async {
    return _sitePost(siteUrl, '/api/v4/user', {
      'email': email,
      'password': password,
      'language': language,
      if (ticket != null) ...{'captcha': captcha, 'ticket': ticket},
    });
  }

  // 发送密码重设邮件（V4）；站点开启 forget_captcha 时需图形验证码
  static Future<dynamic> sendResetEmail(String siteUrl, String email,
      {String? captcha, String? ticket, String language = ''}) async {
    return _sitePost(siteUrl, '/api/v4/user/reset', {
      'email': email,
      'language': language,
      if (ticket != null) ...{'captcha': captcha, 'ticket': ticket},
    });
  }

  // 图形验证码：ticket 一次性有效，image 为 base64（data URI）
  static Future<({String ticket, Uint8List image})> getCaptcha(
      String siteUrl) async {
    final data = await _siteGet(siteUrl, 'captcha');
    final image = data['image'] as String;
    return (
      ticket: data['ticket'] as String,
      image: base64Decode(image.substring(image.indexOf(',') + 1)),
    );
  }

  // 登录（V4 JWT，返回 data.user + data.token）
  // checkCode:false——登录失败需读原始 code/msg（2FA=203、密码错误等）展示给用户
  static Future<dynamic> login(String siteUrl, String email, String password,
      {String? captcha, String? ticket}) async {
    var result = await DioUtil().request('$siteUrl/api/v4/session/token',
        method: DioMethod.post,
        data: {
          'email': email,
          'password': password,
          if (ticket != null) ...{'captcha': captcha, 'ticket': ticket},
        },
        checkCode: false);
    return result;
  }

  // 两步验证登录：sessionId 为 login 返回 203 时的 data（10 分钟内有效）
  static Future<dynamic> login2FA(String siteUrl, String otp, String sessionId) async {
    var result = await DioUtil().request('$siteUrl/api/v4/session/token/2fa',
        method: DioMethod.post,
        data: {'otp': otp, 'session_id': sessionId},
        checkCode: false);
    return result;
  }

  // 刷新 token
  static Future<dynamic> refreshToken(String refreshToken) async {
    var result = await DioUtil().request('/api/v4/session/token/refresh',
        method: DioMethod.post, data: {'refresh_token': refreshToken});
    return result;
  }
}
