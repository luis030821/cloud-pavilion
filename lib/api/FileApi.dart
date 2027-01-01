import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:cloudpavilion/exception/BusinessException.dart';
import 'package:cloudpavilion/exception/DebugReportException.dart';
import 'package:cloudpavilion/exception/LockConflictException.dart';
import 'package:cloudpavilion/util/DioUtil.dart';
import 'package:cloudpavilion/util/SpUtils.dart';
import 'package:cloudpavilion/util/TimeFlowDecoder.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 文件相关 V4 API（URI 定位）
class FileApi {
  /// 用户文件根目录 URI
  static const String myRootUri = 'cloudreve://my';

  /// 「电脑」根目录：各台电脑的同步文件夹存放于 Computer/<主机名>/ 下
  static const String computerRootUri = '$myRootUri/Computer';

  // ---------- 内存缓存（切页秒开，数据变更时失效） ----------

  /// 文件列表缓存（目录+排序 维度，短 TTL）
  static const Duration _listTtl = Duration(seconds: 60);
  static final Map<String, _ListCacheEntry> _listCache = {};

  /// 文件信息缓存（music:* 等元数据，避免播放切歌反复请求）
  static const Duration _infoTtl = Duration(minutes: 10);
  static final Map<String, _InfoCacheEntry> _infoCache = {};

  /// 使指定目录（或全部）的列表缓存失效（上传/删除/移动/重命名后调用）
  static void invalidateListCache({String? uri}) {
    if (uri == null) {
      _listCache.clear();
      return;
    }
    _listCache.removeWhere((key, _) => key.startsWith('$uri|'));
  }

  /// 账号切换 / 重新登录时清空全部缓存，避免跨账号数据串用
  static void clearAllCache() {
    _listCache.clear();
    _infoCache.clear();
    _explorerConfig.clear();
    // 直链 URL 缓存随账号一并清空，防止跨账号复用
    _urlCache.clear();
    _urlCacheExpiryAt.clear();
    _urlCacheLoaded = false;
    // 取消待写入，避免把旧账号直链缓存写回
    _urlCacheWriteTimer?.cancel();
    _urlCacheWriteTimer = null;
    SpUtils.remove(_urlCachePrefKey);
    _clearSnapshots();
  }

  // ---------- 列表快照（持久化：冷启动先显示上次内容，再向服务端刷新） ----------

  static const String _snapshotPrefix = 'list_snapshot_';

  /// 已缓存目录的 URI，按最近使用排序（末尾最新）
  static const String _snapshotIndexKey = '${_snapshotPrefix}index';

  // shortcut: 最多 20 个目录、存于 SharedPreferences（Web 上限约 5MB）；
  // 若需缓存更多目录，改用数据库
  static const int snapshotLimit = 20;

  /// 快照归属（站点 + 账号），防止跨账号显示
  static Future<String> _snapshotOwner() async =>
      '${await _sitePrefix()}|${await SpUtils.getString('currentUserName')}';

  /// 保存目录首页列表，超出上限时淘汰最久未用的目录
  static Future<void> saveSnapshot(
      String uri, String order, Map<String, dynamic> data) async {
    try {
      final value = jsonEncode(
          {'owner': await _snapshotOwner(), 'order': order, 'data': data});
      final sp = await SharedPreferences.getInstance();
      // 读取与写入索引之间不能有 await，避免并发保存互相覆盖
      final uris = [...?sp.getStringList(_snapshotIndexKey)]
        ..remove(uri)
        ..add(uri);
      final over = uris.length > snapshotLimit ? uris.length - snapshotLimit : 0;
      final evicted = uris.sublist(0, over);
      uris.removeRange(0, over);
      sp.setStringList(_snapshotIndexKey, uris);
      for (final old in evicted) {
        sp.remove('$_snapshotPrefix$old');
      }
      await sp.setString('$_snapshotPrefix$uri', value);
    } catch (_) {} // 缓存写入失败（如存储已满）不影响使用
  }

  static Future<Map<String, dynamic>?> readSnapshot(
      String uri, String order) async {
    try {
      final snap = jsonDecode(
          await SpUtils.getString('$_snapshotPrefix$uri')) as Map;
      if (snap['order'] != order || snap['owner'] != await _snapshotOwner()) {
        return null;
      }
      return snap['data'] as Map<String, dynamic>;
    } catch (_) {
      return null; // 没有快照或已损坏
    }
  }

  static Future<void> _clearSnapshots() async {
    final sp = await SharedPreferences.getInstance();
    for (final key in sp.getKeys().toList()) {
      if (key.startsWith(_snapshotPrefix)) await sp.remove(key);
    }
  }

  // ---------- 下载直链缓存（持久化：有效期内复用同一 URL） ----------
  //
  // Cloudreve 直链带有效期（默认 1 小时），每次请求都会签发新 URL；
  // just_audio 的整曲缓存 key = sha256(URL)，URL 一旦变化缓存即失效、整曲重下。
  // 这里把 URL 持久化到本地，有效期内复用同一 URL，保证缓存 key 稳定。

  static const String _urlCachePrefKey = 'download_url_cache_v1';
  static final Map<String, String> _urlCache = {};
  static final Map<String, int> _urlCacheExpiryAt = {};
  static bool _urlCacheLoaded = false;
  /// 待执行的落盘：合并短时间内的多次写入（大量缩略图时避免反复序列化整表）
  static Timer? _urlCacheWriteTimer;

  /// 站点前缀：不同服务器不共享直链缓存
  static Future<String> _sitePrefix() async {
    final base = await SpUtils.getString('CurrentBaseUrl');
    return base.isEmpty ? 'default' : base;
  }

  static Future<void> _loadUrlCache() async {
    if (_urlCacheLoaded) return;
    _urlCacheLoaded = true;
    try {
      final raw = await SpUtils.getString(_urlCachePrefKey);
      if (raw.isEmpty) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final now = DateTime.now().millisecondsSinceEpoch;
      map.forEach((key, v) {
        final e = v as Map<String, dynamic>;
        final exp = (e['expiresAt'] as num?)?.toInt() ?? 0;
        if (exp > now) {
          _urlCache[key] = e['url'] as String;
          _urlCacheExpiryAt[key] = exp;
        }
      });
    } catch (_) {}
  }

  /// 读取一条直链缓存：**必须校验有效期**。
  ///
  /// 直链 TTL 默认 1 小时，而 App 常驻后台可能远超这个时长；若只判断 key 存在，
  /// 就会把过期 URL 交给图片/播放器/下载器，表现为裂图、403 与下载失败。
  /// 命中过期项时立即从内存中移除（服务端仍会签发新 URL，由调用方重新请求）。
  @visibleForTesting
  static String? readUrlCacheForTest(String key) => _readUrlCache(key);

  /// 写入直链缓存（仅供测试构造用例；只写内存，不落盘）
  @visibleForTesting
  static void writeUrlCacheForTest(
      String key, String url, int expiresAtMs) {
    _urlCache[key] = url;
    _urlCacheExpiryAt[key] = expiresAtMs;
  }

  /// 清空直链缓存（仅供测试隔离用例）
  @visibleForTesting
  static void clearUrlCacheForTest() {
    _urlCache.clear();
    _urlCacheExpiryAt.clear();
  }

  static String? _readUrlCache(String key) {
    final url = _urlCache[key];
    if (url == null) return null;
    final expiresAt = _urlCacheExpiryAt[key] ?? 0;
    if (expiresAt <= DateTime.now().millisecondsSinceEpoch) {
      _urlCache.remove(key);
      _urlCacheExpiryAt.remove(key);
      return null;
    }
    return url;
  }

  /// 文件内容已更新（如电脑端同步了新版本）时丢弃其旧直链：
  /// 直链形如 /file/content/<primary_entity>/...，绑定的是旧版本内容。
  @visibleForTesting
  static void dropStaleUrls(dynamic files) {
    if (files is! List || _urlCache.isEmpty) return;
    final entities = {
      for (final f in files.whereType<Map>()) f['path']: f['primary_entity']
    };
    _urlCache.removeWhere((key, url) {
      final parts = key.split('|'); // 站点|uri|download
      final entity = parts.length == 3 ? entities[parts[1]] : null;
      return entity != null &&
          url.contains('/file/content/') &&
          !url.contains('/file/content/$entity/');
    });
  }

  /// 写入一条直链缓存并异步落盘（失败不影响主流程）
  static void _saveUrlCache(String key, String url, int expiresAtMs) {
    _urlCache[key] = url;
    _urlCacheExpiryAt[key] = expiresAtMs;
    _scheduleUrlCacheWrite();
  }

  static void _scheduleUrlCacheWrite() {
    _urlCacheWriteTimer ??= Timer(const Duration(seconds: 1), () async {
      _urlCacheWriteTimer = null;
      try {
        final now = DateTime.now().millisecondsSinceEpoch;
        final map = <String, dynamic>{};
        _urlCache.forEach((k, u) {
          final exp = _urlCacheExpiryAt[k];
          if (exp != null && exp > now) {
            map[k] = {'url': u, 'expiresAt': exp};
          }
        });
        await SpUtils.setString(_urlCachePrefKey, jsonEncode(map));
      } catch (_) {}
    });
  }

  /// 获取单个文件信息（含 metadata，如 music:title / music:artist 等）
  /// [extended] 为 true 时请求扩展信息（所有者 / 共享状态 / 存储实体 / 文件夹大小等），用于详情展示
  static Future<Map<String, dynamic>> getFileInfo(String uri,
      {bool extended = false, bool useCache = true}) async {
    final key = '$uri|extended:$extended';
    final cached = useCache ? _infoCache[key] : null;
    if (cached != null && !cached.isExpired) return cached.data;
    var result = await DioUtil().request('/api/v4/file/info',
        method: DioMethod.get,
        params: {
          'uri': uri,
          if (extended) ...{'extended': 'true', 'folder_summary': 'true'},
        });
    final data = result['data'];
    final map = data is Map
        ? Map<String, dynamic>.from(data)
        : <String, dynamic>{};
    _infoCache[key] = _InfoCacheEntry(map, DateTime.now());
    return map;
  }

  /// 文件列表
  /// 返回响应中的 data（含 files/parent/pagination）
  /// [orderBy]: name/size/updated_at/created_at
  /// [useCache] 为 false 时强制刷新（下拉刷新场景），成功后同样写入缓存
  /// [page] **从 0 开始**：服务端偏移分页按 `Offset(page * page_size)` 取数，
  /// 传 1 会跳过首页。仅在关闭游标分页的站点生效。
  /// [nextPageToken] 游标分页 token。Cloudreve V4 默认开启游标分页
  /// （`use_cursor_pagination=1`），此时 `page` 参数被服务端忽略，
  /// 翻页唯一可靠的方式是把上一页返回的 `pagination.next_token` 回传。
  static Future<Map<String, dynamic>> listFiles(String uri,
      {int page = 0,
      int pageSize = 100,
      String? orderBy,
      String? orderDirection,
      String? nextPageToken,
      bool useCache = true}) async {
    final key =
        '$uri|$page|$pageSize|$orderBy|$orderDirection|$nextPageToken';
    if (useCache) {
      final cached = _listCache[key];
      if (cached != null && !cached.isExpired) return cached.data;
    }
    var result = await DioUtil().request('/api/v4/file',
        method: DioMethod.get,
        params: {
          'uri': uri,
          'page': page,
          'page_size': pageSize,
          if (orderBy != null && orderBy.isNotEmpty) 'order_by': orderBy,
          if (orderDirection != null && orderDirection.isNotEmpty)
            'order_direction': orderDirection,
          if (nextPageToken != null && nextPageToken.isNotEmpty)
            'next_page_token': nextPageToken,
        });
    final data = result['data'];
    final map = data is Map
        ? Map<String, dynamic>.from(data)
        : <String, dynamic>{};
    await _loadUrlCache();
    dropStaleUrls(map['files']);
    _listCache[key] = _ListCacheEntry(map, DateTime.now());
    return map;
  }

  /// 新建文件/文件夹（type: 'file' | 'folder'）
  static Future<void> createFile(String uri, String type,
      {bool errOnConflict = false, Map<String, String>? metadata}) async {
    await DioUtil().request('/api/v4/file/create',
        method: DioMethod.post,
        data: {
          'uri': uri,
          'type': type,
          'err_on_conflict': errOnConflict,
          if (metadata != null) 'metadata': metadata,
        });
    invalidateListCache();
  }

  /// 新建文件夹
  static Future<void> createFolder(String parentUri, String name) async {
    final uri =
        parentUri.endsWith('/') ? '$parentUri$name' : '$parentUri/$name';
    await createFile(uri, 'folder');
  }

  /// 流式打包下载的签名直链：服务端边压缩边发送，不在网盘生成文件。
  /// 限时有效且无法 Range 续传，因此不缓存
  static Future<String> getArchiveUrl(List<String> uris) async {
    final result = await DioUtil().request('/api/v4/file/url',
        method: DioMethod.post, data: {'uris': uris, 'archive': true});
    return (result['data']['urls'] as List).first['url'] as String;
  }

  /// 重命名
  static Future<void> renameFile(String uri, String newName) async {
    await DioUtil().request('/api/v4/file/rename',
        method: DioMethod.post, data: {'uri': uri, 'new_name': newName});
    invalidateListCache();
  }

  /// 添加或移除一个标签。标签即 `tag:<名称>` 元数据，值为颜色（可为空），与官方网页端一致
  static Future<void> patchTag(String uri, String name,
      {bool remove = false}) async {
    await DioUtil().request('/api/v4/file/metadata',
        method: DioMethod.patch,
        data: {
          'uris': [uri],
          'patches': [
            {'key': 'tag:$name', if (remove) 'remove': true else 'value': ''}
          ],
        });
    await _invalidateFile(uri);
  }

  /// 创建（或取回）文件直链。直链长期有效且无需登录即可访问
  static Future<String> createDirectLink(String uri) async {
    final result = await DioUtil().request('/api/v4/file/source',
        method: DioMethod.put,
        data: {
          'uris': [uri]
        });
    // 详情里的 direct_links 随之变化
    _infoCache.removeWhere((key, _) => key.startsWith('$uri|extended:'));
    return result['data'].first['link'] as String;
  }

  /// 删除（默认进回收站；skipSoftDelete=true 为彻底删除）
  /// 若目标被占用（锁冲突 Code=40073），抛出 [LockConflictException] 供「强制解锁」处理；
  /// 其它非 0 业务码（无权限 / 参数错误等）由 `DioUtil.request` 统一抛 [BusinessException]
  static Future<void> deleteFiles(List<String> uris,
      {bool skipSoftDelete = false}) async {
    try {
      await DioUtil().request('/api/v4/file',
          method: DioMethod.delete,
          data: {'uris': uris, 'skip_soft_delete': skipSoftDelete});
    } on BusinessException catch (e) {
      // 文件被占用（40073）：抛 LockConflictException 供「强制解锁」处理
      if (e.code == 40073) {
        throw LockConflictException(_conflictTokens(e.data));
      }
      rethrow;
    }
    invalidateListCache();
  }

  /// 强制解锁被占用的文件（Cloudreve 锁冲突 40073 场景，token 取自冲突响应）
  static Future<void> unlockFiles(List<String> tokens) async {
    if (tokens.isEmpty) return;
    await DioUtil().request('/api/v4/file/lock',
        method: DioMethod.delete, data: {'tokens': tokens});
  }

  /// 从锁冲突响应 data（[BusinessException.data]）中提取各文件的解锁 token
  static List<String> _conflictTokens(dynamic data) {
    if (data is List) {
      return data
          .map<String?>((c) => c is Map ? c['token']?.toString() : null)
          .whereType<String>()
          .toList();
    }
    return const [];
  }

  /// 移动 / 复制文件到目标文件夹
  /// [copy] 为 true 时复制，false 时移动
  static Future<void> moveOrCopyFiles(List<String> uris, String dst,
      {bool copy = false}) async {
    await DioUtil().request('/api/v4/file/move',
        method: DioMethod.post,
        data: {'uris': uris, 'dst': dst, 'copy': copy});
    invalidateListCache();
  }

  /// 获取图片缩略图 URL
  /// 自动处理混淆 URL 解码与相对路径补全；非图片或失败时返回 null。
  /// 缩略图直链带有效期（默认 1 小时）：持久化复用同一 URL，
  /// 保证 CachedImage 缓存 key（url）稳定，避免每次浏览列表重复下载缩略图。
  /// 同一键的并发请求合并为一次
  static final Map<String, Future<String?>> _thumbInflight = {};

  /// 缩略图缓存键：区分站点、账号与文件版本，避免串号或显示旧图
  static Future<String> thumbnailKey(String uri, [String entity = '']) async =>
      '${await _snapshotOwner()}|thumb|$uri|$entity';

  static Future<String?> getThumbnailUrl(String uri,
      {String entity = ''}) async {
    await _loadUrlCache();
    final key = await thumbnailKey(uri, entity);
    final cached = _readUrlCache(key);
    if (cached != null) return cached;
    return _thumbInflight[key] ??= _requestThumbnailUrl(uri, key)
        // 回调不能返回 remove 的结果（即本 Future），否则会自己等自己
        .whenComplete(() {
      _thumbInflight.remove(key);
    });
  }

  static Future<String?> _requestThumbnailUrl(String uri, String key) async {
    var result = await DioUtil().request('/api/v4/file/thumb',
        method: DioMethod.get, params: {'uri': uri});
    final data = result['data'];
    if (data == null) return null;
    var url = data['url']?.toString() ?? '';
    if (url.isEmpty) return null;
    if (data['obfuscated'] == true) {
      final decoded = TimeFlowDecoder.decode(url);
      if (decoded == null || decoded.isEmpty) return null;
      url = decoded;
    }
    if (url.startsWith('/')) {
      final base = await SpUtils.getString('CurrentBaseUrl');
      url = '$base$url';
    }

    // 与下载直链同机制：有效期取接口 expires，缺省按 1 小时，预留安全余量
    DateTime? expires;
    final rawExpires = data['expires'];
    if (rawExpires is String && rawExpires.isNotEmpty) {
      expires = DateTime.tryParse(rawExpires);
    }
    final now = DateTime.now();
    final ttlMs = expires == null
        ? const Duration(hours: 1).inMilliseconds
        : expires.difference(now).inMilliseconds;
    final marginMs = (ttlMs * 0.1).clamp(10000, 60000).toInt();
    _saveUrlCache(key, url, now.millisecondsSinceEpoch + ttlMs - marginMs);
    return url;
  }

  /// 回收站根 URI
  static const String trashUri = 'cloudreve://trash';

  /// 从回收站恢复文件
  static Future<void> restoreFiles(List<String> uris) async {
    await DioUtil().request('/api/v4/file/restore',
        method: DioMethod.post, data: {'uris': uris});
    invalidateListCache();
  }

  /// 获取下载/预览临时直链（无需认证头即可访问）
  /// [download] 为 true 时浏览器会下载而不是直接预览
  static Future<String> getDownloadUrl(String uri,
      {bool download = true, bool useCache = true}) async {
    // 直链带有效期（默认 1 小时）：有效期内复用同一 URL，保证
    // just_audio 缓存 key（sha256(url)）稳定，避免 app 重启 / 直链过期后整曲重下
    await _loadUrlCache();
    final key = '${await _sitePrefix()}|$uri|$download';
    final cached = useCache ? _readUrlCache(key) : null;
    if (cached != null) return cached;

    var result = await DioUtil().request('/api/v4/file/url',
        method: DioMethod.post, data: {'uris': [uri], 'download': download});
    final urls = result['data']['urls'] as List;
    final url = urls.first['url'] as String;
    if (!useCache) return url;

    // 过期时间：优先取接口返回的 expires（RFC3339），缺失时按默认 1 小时兜底；
    // 预留安全余量（TTL 的 10%，10s~60s），避免在直链失效边缘复用旧 URL
    DateTime? expires;
    final rawExpires = (result['data'] as Map?)?['expires'];
    if (rawExpires is String && rawExpires.isNotEmpty) {
      expires = DateTime.tryParse(rawExpires);
    }
    final now = DateTime.now();
    final ttlMs = expires == null
        ? const Duration(hours: 1).inMilliseconds
        : expires.difference(now).inMilliseconds;
    final marginMs = (ttlMs * 0.1).clamp(10000, 60000).toInt();
    _saveUrlCache(key, url, now.millisecondsSinceEpoch + ttlMs - marginMs);
    return url;
  }

  /// 指定版本（entity）的下载直链；不缓存，避免与当前版本的直链混用
  static Future<String> getEntityDownloadUrl(String uri, String entity) async {
    final result = await DioUtil().request('/api/v4/file/url',
        method: DioMethod.post,
        data: {
          'uris': [uri],
          'download': true,
          'entity': entity,
        });
    return result['data']['urls'].first['url'] as String;
  }

  /// 将历史版本设为当前版本
  static Future<void> setCurrentVersion(String uri, String version) =>
      _changeVersion('/api/v4/file/version/current', DioMethod.post, uri, version);

  /// 永久删除一个历史版本（服务端拒绝删除当前版本）
  static Future<void> deleteVersion(String uri, String version) =>
      _changeVersion('/api/v4/file/version', DioMethod.delete, uri, version);

  static Future<void> _changeVersion(
      String path, DioMethod method, String uri, String version) async {
    try {
      await DioUtil().request(path,
          method: method, data: {'uri': uri, 'version': version});
    } finally {
      // 超时等情况下服务端可能已生效，失败时同样失效
      await _invalidateFile(uri);
    }
  }

  /// 文件内容变化后丢弃其列表 / 详情 / 直链缓存
  static Future<void> _invalidateFile(String uri) async {
    invalidateListCache();
    _infoCache.removeWhere((key, _) => key.startsWith('$uri|extended:'));
    await _loadUrlCache();
    final site = await _sitePrefix();
    for (final key in ['$site|$uri|true', '$site|$uri|false']) {
      _urlCache.remove(key);
      _urlCacheExpiryAt.remove(key);
    }
    _scheduleUrlCacheWrite();
  }

  /// 创建上传会话
  /// 返回 data（含 session_id / chunk_size / expires）
  /// [mimeType]/[lastModified] 为空时不传，由服务器自动推断
  /// [previous] 非空时覆盖已有文件（新增版本）；服务端当前版本与之不符则拒绝
  static Future<Map<String, dynamic>> createUploadSession(String uri, int size,
      {String? mimeType, int? lastModified, String? previous}) async {
    final result = await DioUtil().request('/api/v4/file/upload',
        method: DioMethod.put,
        data: {
          'uri': uri,
          'size': size,
          if (mimeType != null && mimeType.isNotEmpty) 'mime_type': mimeType,
          if (lastModified != null) 'last_modified': lastModified,
          if (previous != null) ...{
            'entity_type': 'version',
            'previous': previous,
          },
        });
    final data = result['data'];
    if (data == null) {
      // 服务器拒绝了上传会话创建，透出具体原因
      throw DebugReportException(
          result['msg']?.toString() ?? l10n.uploadSessionFailed);
    }
    return data;
  }

  /// 取消 / 删除上传会话，释放被占用的目标名称。
  /// 上传被取消或失败后应先调用本方法释放会话，否则该 URI 一直被占用，
  /// 重试 / 再次上传同名文件会提示「同名对象已存在」
  static Future<void> deleteUploadSession(String sessionId, String uri) async {
    await DioUtil().request('/api/v4/file/upload',
        method: DioMethod.delete,
        data: {'id': sessionId, 'uri': uri});
  }

  /// 上传分片（octet-stream）；[data] 为字节或流，流须在 [headers] 中给出长度
  static Future<void> uploadChunk(
    String sessionId,
    int index,
    Object data, {
    Map<String, dynamic>? headers,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    await DioUtil().request('/api/v4/file/upload/$sessionId/$index',
        method: DioMethod.post,
        data: data,
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
        options: Options(
          contentType: 'application/octet-stream',
          headers: headers,
        ));
  }

  /// 写入文件内容（文件不存在时自动创建；用于新建文件 / 编辑文本）
  static Future<void> updateFileContent(String uri, String content) async {
    await DioUtil().request('/api/v4/file/content',
        method: DioMethod.put,
        params: {'uri': uri},
        data: Uint8List.fromList(utf8.encode(content)),
        options: Options(contentType: 'application/octet-stream'));
    invalidateListCache();
  }

  // ---------- 站点 explorer 配置（全文搜索 / WOPI 查看器，按站点缓存） ----------

  static final Map<String, Map<String, dynamic>> _explorerConfig = {};

  /// 读取站点 explorer 配置；失败时返回 null 且不缓存（下次重试）
  static Future<Map<String, dynamic>?> _getExplorerConfig() async {
    final site = await _sitePrefix();
    final cached = _explorerConfig[site];
    if (cached != null) return cached;
    try {
      final result = await DioUtil()
          .request('/api/v4/site/config/explorer', method: DioMethod.get);
      final data = result['data'];
      if (data is! Map) return null;
      final map = Map<String, dynamic>.from(data);
      _explorerConfig[site] = map;
      return map;
    } catch (_) {
      return null;
    }
  }

  /// 站点是否启用全文搜索（文档内容检索）
  static Future<bool> isFtsEnabled() async =>
      (await _getExplorerConfig())?['full_text_search'] == true;

  /// 全文搜索；返回 data（hits: [{file, content}] + total）。
  /// 翻页用 [offset]（服务端按其页大小返回，total 为总数）
  static Future<Map<String, dynamic>> searchFullText(String query,
      {int offset = 0}) async {
    final result = await DioUtil().request('/api/v4/file/search',
        method: DioMethod.get,
        params: {'query': query, if (offset > 0) 'offset': offset});
    final data = result['data'];
    return data is Map
        ? Map<String, dynamic>.from(data)
        : <String, dynamic>{'hits': const [], 'total': 0};
  }

  /// 站点是否配置了覆盖 [ext] 的 WOPI 查看器（在线编辑 docx / xlsx 等）
  static Future<bool> hasOfficeViewer(String ext) async =>
      await _wopiViewerId(ext) != null;

  /// 用站点的 WOPI 查看器在线打开文件：创建查看会话并返回可访问地址。
  /// 返回 null 表示站点没有覆盖该后缀的查看器；会话创建失败抛异常
  static Future<String?> openInOfficeUrl(String uri, String ext,
      {bool dark = false, String lang = 'en'}) async {
    final viewerId = await _wopiViewerId(ext);
    if (viewerId == null) return null;
    final result = await DioUtil().request('/api/v4/file/viewerSession',
        method: DioMethod.put,
        data: {'uri': uri, 'viewer_id': viewerId, 'preferred_action': 'edit'});
    final data = result['data'];
    final session = data is Map ? data['session'] : null;
    final src = data is Map ? data['wopi_src']?.toString() ?? '' : '';
    if (src.isEmpty || session is! Map) {
      throw DebugReportException(l10n.officeUnavailable);
    }
    return buildWopiUrl(src, Map<String, dynamic>.from(session),
        dark: dark, lang: lang);
  }

  /// 拼接 WOPI 打开地址：动作地址已含 WOPISrc 与查询模板。服务端把发现模板
  /// 里的语言占位符换成 'lng'（lang / UI_LLCC / DC_LLCC）、主题换成
  /// 'darkmode'（Collabora 的 THEME_ID，1=浅色 2=深色）；这里填实际值，
  /// 令牌按 WOPI 规范走查询参数。只改已有参数的值，不猜模板键名
  @visibleForTesting
  static String buildWopiUrl(String src, Map<String, dynamic> session,
      {required bool dark, required String lang}) {
    final u = Uri.parse(src);
    final q = Map<String, String>.from(u.queryParameters);
    final lng = lang.toLowerCase();
    final theme = dark ? '2' : '1';
    for (final k in q.keys.toList()) {
      if (k == 'lang' || k == 'UI_LLCC' || k == 'DC_LLCC') q[k] = lng;
      if (k == 'THEME_ID' || k == 'darkmode') q[k] = theme;
    }
    q['access_token'] = session['access_token']?.toString() ?? '';
    q['access_token_ttl'] = session['expires']?.toString() ?? '0';
    return u.replace(queryParameters: q).toString();
  }

  /// 在站点配置里找覆盖 [ext] 的 WOPI 查看器 ID；
  /// default_viewer_mapping 优先，其次第一个声明该后缀的查看器
  static Future<String?> _wopiViewerId(String ext) async {
    final config = await _getExplorerConfig();
    if (config == null) return null;
    final groups = config['file_viewers'];
    final wopis = <Map<String, dynamic>>[
      if (groups is List)
        for (final g in groups)
          if (g is Map)
            for (final v in (g['viewers'] ?? const []) as List)
              if (v is Map && v['type'] == 'wopi' && v['disabled'] != true)
                Map<String, dynamic>.from(v),
    ];
    if (wopis.isEmpty) return null;
    final mapping = config['default_viewer_mapping'];
    if (mapping is Map) {
      final id = mapping[ext]?.toString();
      if (wopis.any((v) => v['id']?.toString() == id)) return id;
    }
    for (final v in wopis) {
      final exts = v['exts'];
      if (exts is List &&
          exts.map((e) => e.toString().toLowerCase()).contains(ext)) {
        return v['id']?.toString();
      }
    }
    return null;
  }
}

/// 文件列表缓存条目
class _ListCacheEntry {
  final Map<String, dynamic> data;
  final DateTime at;
  bool get isExpired =>
      DateTime.now().difference(at) > FileApi._listTtl;

  _ListCacheEntry(this.data, this.at);
}

/// 文件信息缓存条目
class _InfoCacheEntry {
  final Map<String, dynamic> data;
  final DateTime at;
  bool get isExpired =>
      DateTime.now().difference(at) > FileApi._infoTtl;

  _InfoCacheEntry(this.data, this.at);
}
