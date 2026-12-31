import 'package:cloudpavilion/util/DioUtil.dart';

/// 用户相关 V4 API
class UserApi {
  /// 存储容量（返回 data: {total, used}，单位字节）
  static Future<Map<String, dynamic>> getCapacity() async {
    var result = await DioUtil()
        .request('/api/v4/user/capacity', method: DioMethod.get);
    return result['data'];
  }

  /// 固定的文件夹 [{uri, name}]（官方网页端侧边栏的固定项）
  static Future<List> getPins() async {
    final result =
        await DioUtil().request('/api/v4/user/me', method: DioMethod.get);
    return result['data']['pined'] as List? ?? const [];
  }

  static Future<void> pin(String uri, String name) => DioUtil().request(
      '/api/v4/file/pin',
      method: DioMethod.put,
      data: {'uri': uri, 'name': name});

  static Future<void> unpin(String uri) => DioUtil().request('/api/v4/file/pin',
      method: DioMethod.delete, data: {'uri': uri});
}
