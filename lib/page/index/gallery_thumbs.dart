import 'dart:async';
import 'dart:typed_data';

import 'package:photo_manager/photo_manager.dart';

/// 缩略图的缓存与请求队列。
///
/// 系统端按先后顺序生成缩略图且无法取消：快速滚动时若直接全部发出，
/// 眼前的照片要排在早已滑过的照片后面，只能一直显示灰块。
/// 因此这里限制同时请求数、后来者优先，并丢弃已滑出屏幕、尚未发出的请求。
class _Request {
  final AssetEntity asset;
  final int size;
  final done = Completer<Uint8List?>();
  int listeners = 0;

  _Request(this.asset, this.size);
}

const _parallel = 6;
const _maxBytes = 96 * 1024 * 1024;

// 按最近使用排序（末尾最新）
final _bytes = <String, Uint8List>{};
var _total = 0;
final _requests = <String, _Request>{};
// 尚未发出的请求，从末尾取
final _waiting = <String>{};
var _active = 0;

String thumbKey(AssetEntity asset, int size) =>
    '${asset.id}|${asset.modifiedDateSecond}|$size';

Uint8List? cachedThumb(String key) {
  final data = _bytes.remove(key);
  if (data != null) _bytes[key] = data;
  return data;
}

/// 每次调用须对应一次 [releaseThumb]
Future<Uint8List?> requestThumb(AssetEntity asset, int size) {
  final key = thumbKey(asset, size);
  final data = cachedThumb(key);
  final request = _requests[key];
  if (data != null && request == null) return Future.value(data);
  final entry = request ?? (_requests[key] = _Request(asset, size));
  entry.listeners++;
  // 重新需要的排到最前
  if (request == null || _waiting.remove(key)) _waiting.add(key);
  _pump();
  return entry.done.future;
}

void releaseThumb(String key) {
  final request = _requests[key];
  if (request == null || --request.listeners > 0) return;
  if (_waiting.remove(key)) {
    _requests.remove(key);
    request.done.complete(null);
  }
}

void _pump() {
  while (_active < _parallel && _waiting.isNotEmpty) {
    final key = _waiting.last;
    _waiting.remove(key);
    _active++;
    unawaited(_load(key, _requests[key]!));
  }
}

Future<void> _load(String key, _Request request) async {
  Uint8List? data;
  try {
    data = await request.asset
        .thumbnailDataWithSize(ThumbnailSize.square(request.size), quality: 85)
        // 个别请求永不返回时不能一直占着名额
        .timeout(const Duration(seconds: 15));
  } catch (_) {
    // 失败不缓存，下次显示时重试
  }
  if (data != null) {
    _total += data.length - (_bytes.remove(key)?.length ?? 0);
    _bytes[key] = data;
    while (_total > _maxBytes) {
      _total -= _bytes.remove(_bytes.keys.first)!.length;
    }
  }
  _requests.remove(key);
  _active--;
  request.done.complete(data);
  _pump();
}
