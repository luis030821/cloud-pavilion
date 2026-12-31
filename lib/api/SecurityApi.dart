import 'package:cloudpavilion/util/DioUtil.dart';

/// 账号安全相关 API（重设密码），对齐 Cloudreve V4 后端
class SecurityApi {
  /// 重设密码（需输入当前密码）
  static Future<void> changePassword(
      String currentPassword, String newPassword) async {
    await DioUtil().request('/api/v4/user/setting',
        method: DioMethod.patch,
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
        });
  }

  /// two_fa_enabled y passkeys [{id, name, created_at, used_at?}]
  static Future<Map<String, dynamic>> settings() async =>
      (await DioUtil().request('/api/v4/user/setting'))['data'];

  /// Secreto TOTP nuevo; el servidor lo recuerda 10 minutos
  static Future<String> init2FA() async =>
      (await DioUtil().request('/api/v4/user/setting/2fa'))['data'];

  static Future<void> set2FA(bool enabled, String code) async {
    await DioUtil().request('/api/v4/user/setting',
        method: DioMethod.patch,
        data: {'two_fa_enabled': enabled, 'two_fa_code': code});
  }

  static Future<void> deletePasskey(String id) async {
    await DioUtil().request('/api/v4/user/authn',
        method: DioMethod.delete, params: {'id': id});
  }
}
