import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/util/DioUtil.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 分享相关 V4 API
class ShareApi {
  /// 校验响应业务码，非 0 时抛出带服务端提示的异常
  static dynamic _checkData(dynamic result) {
    if (result is Map && result['code'] != 0) {
      throw Exception(result['msg']?.toString() ?? l10n.requestFailed);
    }
    return result['data'];
  }

  /// 创建分享链接
  /// 返回分享链接 url（可能为相对路径 /s/xxx，或服务端直接返回完整链接），
  /// 调用方需用 _buildShareUrl 拼接站点地址
  static Future<String> createShare(String uri,
      {bool isPrivate = false,
      int? expireSeconds,
      String? password,
      int? remainDownloads}) async {
    var result = await DioUtil().request('/api/v4/share',
        method: DioMethod.put,
        data: {
          'uri': uri,
          'is_private': isPrivate,
          'password': password,
          // 后端字段名为 downloads（下载后自动过期），0 表示不限次数
          'downloads': remainDownloads ?? 0,
          // expire 单位为秒，0 表示永久有效
          'expire': expireSeconds ?? 0,
          'permissions': {
            'anonymous': 'AQ==',
            'everyone': 'AQ==',
          },
        });
    final data = _checkData(result);
    // 兼容服务端返回 Map（含 url 字段）或字符串两种形态
    return data is Map ? (data['url']?.toString() ?? '') : data.toString();
  }

  /// 获取分享详情（owner_extended 后返回 source_uri 等私有字段）
  /// 私有分享需携带 password，否则后端解析分享 URI 时密码校验失败
  static Future<Map<String, dynamic>> getShareInfo(String shareId,
      {String? password}) async {
    var result = await DioUtil().request('/api/v4/share/info/$shareId',
        method: DioMethod.get,
        params: {
          'owner_extended': true,
          if (password != null && password.isNotEmpty) 'password': password,
        });
    final data = _checkData(result);
    return data is Map ? Map<String, dynamic>.from(data) : {};
  }

  /// 编辑分享链接（修改有效期 / 下载次数）
  /// uri 为分享源文件 URI，需通过 getShareInfo 获取
  /// 注：V4 后端编辑接口仅更新有效期与下载次数，不支持修改访问密码
  static Future<String> updateShare(String shareId,
      {required String uri, int? expireSeconds, int? remainDownloads}) async {
    var result = await DioUtil().request('/api/v4/share/$shareId',
        method: DioMethod.post,
        data: {
          'uri': uri,
          'downloads': remainDownloads ?? 0,
          'expire': expireSeconds ?? 0,
        });
    final data = _checkData(result);
    return data is Map ? (data['url']?.toString() ?? '') : data.toString();
  }

  /// 解析他人发来的链接：/s/{id}[/{password}] 或 /home?path=cloudreve://...@share
  static ({String id, String? password})? parseLink(String text) {
    final uri = Uri.tryParse(text.trim());
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      return null;
    }
    final path = uri.queryParameters['path'];
    if (path != null && path.startsWith('cloudreve://')) {
      final target = Uri.tryParse(path);
      if (target == null || target.host != 'share') return null;
      final user = target.userInfo.split(':');
      if (user.first.isEmpty) return null;
      return (
        id: user.first,
        password: user.length > 1 ? Uri.decodeComponent(user[1]) : null
      );
    }
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    final s = segments.lastIndexOf('s');
    if (s < 0 || s + 1 >= segments.length) return null;
    return (
      id: segments[s + 1],
      password: s + 2 < segments.length ? segments[s + 2] : null
    );
  }

  /// 在 [folderUri] 下创建指向分享内容的快捷方式（与官方 Web 端一致）。
  /// 服务端不允许把他人文件复制到自己的空间，分享失效后快捷方式随之失效
  static Future<void> createShortcut(String folderUri, String shareId,
      String? password, Map<String, dynamic> info) async {
    final auth = password == null || password.isEmpty
        ? shareId
        : '$shareId:${Uri.encodeComponent(password)}';
    var target = 'cloudreve://$auth@share';
    final isFile = info['source_type'] == 0;
    // 列目录同时确认有访问权限；单文件分享的快捷方式指向文件本身
    final listing = await FileApi.listFiles(target, useCache: false);
    if (isFile) target = listing['files'][0]['path'] as String;
    final name = info['name'] as String;
    await FileApi.createFile(
        '$folderUri/${Uri.encodeComponent(name)}', isFile ? 'file' : 'folder',
        errOnConflict: true,
        metadata: {
          FileItemModel.redirectKey: target,
          'sys:shared_owner': info['owner']['id'].toString(),
        });
  }

  /// 拼接完整分享链接（兼容服务端返回相对路径或完整链接两种形态）
  static String buildFullUrl(String siteUrl, dynamic url) {
    var p = url is Map ? (url['url']?.toString() ?? '') : url.toString();
    if (p.startsWith('http://') || p.startsWith('https://')) return p;
    if (p.isEmpty) return siteUrl;
    return p.startsWith('/') ? '$siteUrl$p' : '$siteUrl/$p';
  }

  /// 我的全部分享（按游标翻页取完，返回各页 data.shares 合并结果）
  /// orderBy 支持：id（创建时间）/ views（访问量）等；orderDirection：asc / desc
  static Future<List<dynamic>> listMyShares(
      {String? orderBy, String? orderDirection}) async {
    final shares = <dynamic>[];
    var token = '';
    do {
      var result = await DioUtil().request('/api/v4/share',
          method: DioMethod.get,
          params: {
            // 服务端限制 page_size 为 10~100
            'page_size': 100,
            if (orderBy != null && orderBy.isNotEmpty) 'order_by': orderBy,
            if (orderDirection != null && orderDirection.isNotEmpty)
              'order_direction': orderDirection,
            if (token.isNotEmpty) 'next_page_token': token,
          });
      // 校验业务码并防御 data 为 null，避免失败时静默显示空列表
      final data = _checkData(result);
      if (data is! Map) break;
      final page = data['shares'] as List? ?? [];
      shares.addAll(page);
      // 空页即停，防止无限续拉
      token = page.isEmpty
          ? ''
          : data['pagination']?['next_token']?.toString() ?? '';
    } while (token.isNotEmpty);
    return shares;
  }

  /// 删除分享链接（校验业务码，失败时抛异常避免「静默成功」）
  static Future<void> deleteShare(String shareId) async {
    final result = await DioUtil().request('/api/v4/share/$shareId',
        method: DioMethod.delete);
    _checkData(result);
  }
}
