import 'dart:async';

/// 限频落盘：空闲时立即写入，之后每个 [interval] 内最多再写一次（合并期间的变更）。
/// 写入串行执行；退出、切换账号前调用 [flush] 写出尚未落盘的变更
class SaveThrottle {
  SaveThrottle(this._write, {this.interval = const Duration(seconds: 1)}) {
    _all.add(this);
  }

  static final List<SaveThrottle> _all = [];

  /// 应用转入后台 / 退出前写出所有尚未落盘的记录
  static Future<void> flushAll() => Future.wait(_all.map((t) => t.flush()));

  final Future<void> Function() _write;
  final Duration interval;
  Timer? _timer;
  bool _dirty = false;
  Future<void> _chain = Future.value();

  Future<void> save() {
    _dirty = true;
    if (_timer == null) _run();
    return _chain;
  }

  void _run() {
    _timer = Timer(interval, () {
      _timer = null;
      if (_dirty) _run();
    });
    flush();
  }

  Future<void> flush() {
    if (!_dirty) return _chain;
    _dirty = false;
    // 写入失败（如存储已满）不影响传输本身
    return _chain = _chain.then((_) => _write()).catchError((Object _) {});
  }
}
