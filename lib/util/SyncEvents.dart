// ignore_for_file: file_names
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'DioUtil.dart';

/// 订阅一个云端文件夹（含全部子级）的变更事件（SSE），断线按退避重连
///
/// 事件只作为「该同步了」的提示，内容一概不用。服务端未开启或不支持时
/// [connected] 保持 false。
class SyncEvents {
  /// [isActive] 返回 false 时（账号已切换）暂不发起请求
  SyncEvents(this.uri, this.isActive, this.onHint) {
    _run();
  }

  final String uri;
  final Future<bool> Function() isActive;
  final void Function() onHint;

  bool connected = false;
  final _cancel = CancelToken();
  Timer? _retry;
  Completer<void>? _waiting;

  void close() {
    connected = false;
    _cancel.cancel();
    _retry?.cancel();
    _waiting?.complete();
    _waiting = null;
  }

  Future<void> _run() async {
    const first = Duration(seconds: 5);
    var delay = first;
    var clientId = _uuid();
    while (!_cancel.isCancelled) {
      try {
        if (await isActive()) {
          // 两次数据间隔受 receiveTimeout（60 秒）限制，服务端每 30 秒保活
          final body = await DioUtil().request<dynamic>('/api/v4/file/events',
              params: {'uri': uri},
              cancelToken: _cancel,
              options: Options(
                  responseType: ResponseType.stream,
                  headers: {'X-Cr-Client-Id': clientId}));
          final stream = body as ResponseBody;
          final type = stream.headers['content-type']?.join() ?? '';
          // 出错时服务端以 200 + JSON 回应
          if (!type.startsWith('text/event-stream')) {
            await stream.stream.drain<void>();
          } else {
            await for (final line in stream.stream
                .cast<List<int>>()
                .transform(utf8.decoder)
                .transform(const LineSplitter())) {
              if (_cancel.isCancelled) break;
              if (!line.startsWith('event:')) continue;
              final name = line.substring(6).trim();
              if (name == 'subscribed' || name == 'resumed') {
                connected = true;
                delay = first;
                // 订阅之前的变更不会推送，补一次同步
                onHint();
              } else if (name == 'event') {
                onHint();
              }
            }
          }
        }
      } catch (_) {
        // 异常中断时服务端可能还当旧连接在线，它稍后的退订会让同一 ID 的
        // 新连接收不到事件
        clientId = _uuid();
      }
      connected = false;
      if (_cancel.isCancelled) return;
      final waiting = _waiting = Completer<void>();
      _retry = Timer(delay, () {
        _waiting = null;
        waiting.complete();
      });
      await waiting.future;
      delay = delay * 2 > const Duration(minutes: 5)
          ? const Duration(minutes: 5)
          : delay * 2;
    }
  }

  static String _uuid() {
    final random = Random.secure();
    final b = List.generate(16, (_) => random.nextInt(256));
    b[6] = b[6] & 0x0f | 0x40;
    b[8] = b[8] & 0x3f | 0x80;
    final hex = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
