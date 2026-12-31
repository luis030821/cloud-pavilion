import 'package:flutter/foundation.dart';
import 'package:cloudpavilion/api/UserApi.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'SyncManager.dart';

typedef Pin = ({String uri, String name});

/// 收藏的文件夹：保存在服务端，与官方网页端侧边栏的固定项共用
class Pins {
  Pins._();

  static final ValueNotifier<List<Pin>> list = ValueNotifier(const []);

  /// 请求在「存储」页打开的收藏；处理后置空
  static final ValueNotifier<Pin?> open = ValueNotifier(null);

  static String _owner = '';
  static int _seq = 0;

  static Future<void> load() async {
    final seq = ++_seq;
    final owner = await SyncManager.currentAccount();
    if (seq != _seq) return;
    if (owner != _owner) {
      _owner = owner;
      list.value = const [];
    }
    try {
      final raw = await UserApi.getPins();
      if (seq != _seq) return;
      list.value = [
        for (final p in raw)
          if (_parse(p) case final pin?) pin
      ];
    } catch (_) {
      // 仅是快捷入口：获取失败时保留现有列表
    }
  }

  /// 网页端还能固定搜索结果、回收站等，应用内无法作为文件夹打开，忽略
  static Pin? _parse(Object? raw) {
    if (raw is! Map) return null;
    final uri = Uri.tryParse('${raw['uri']}');
    if (uri == null ||
        uri.hasQuery ||
        (uri.host != 'my' && uri.host != 'share')) {
      return null;
    }
    final name = '${raw['name'] ?? ''}';
    return (
      uri: '${raw['uri']}',
      name: name.isNotEmpty
          ? name
          : _segments(uri).lastOrNull ??
              (uri.host == 'my' ? l10n.myFiles : uri.userInfo.split(':').first)
    );
  }

  static Iterable<String> _segments(Uri uri) =>
      uri.pathSegments.where((s) => s.isNotEmpty);

  /// 同一路径可能有不同的编码写法，比较解码后的内容
  static String _key(String raw) {
    final uri = Uri.parse(raw);
    return '${uri.userInfo}@${uri.host}/${_segments(uri).join('/')}';
  }

  static Pin? of(FileItemModel dir) => list.value
      .where((p) => _key(p.uri) == _key(dir.contentPath))
      .firstOrNull;

  static Future<void> add(FileItemModel dir) async {
    await UserApi.pin(dir.contentPath, dir.name);
    await load();
  }

  static Future<void> remove(Pin pin) async {
    await UserApi.unpin(pin.uri);
    await load();
  }

  /// 打开 [pin] 后的面包屑：自己的文件逐级展开，他人的分享只有一级
  static List<FileItemModel> trail(Pin pin) {
    FileItemModel dir(String name, String path) =>
        FileItemModel(type: 1, id: '', name: name, size: 0, path: path);
    final uri = Uri.parse(pin.uri);
    if (uri.host != 'my') return [dir(pin.name, pin.uri)];
    var path = 'cloudreve://my';
    return [
      for (final s in _segments(uri))
        dir(s, path = '$path/${Uri.encodeComponent(s)}')
    ];
  }
}
