/// 文件夹在快照中的签名（文件则为随内容变化的字符串）
const String syncDir = 'dir';

/// 云端版本与本地版本的签名对
typedef SyncPair = ({String local, String remote});

enum SyncOp {
  upload,
  download,

  /// 两端都有且都变化：内容相同则直接采纳，否则保留两份
  merge,
  deleteLocal,
  deleteRemote,
  mkdirLocal,
  mkdirRemote,

  /// 一端是文件、另一端是同名文件夹：无法自动处理
  clash,
}

typedef SyncAction = ({SyncOp op, String path});

String syncParent(String path) {
  final i = path.lastIndexOf('/');
  return i < 0 ? '' : path.substring(0, i);
}

/// 三方比对：[base] 为上次同步后的快照，[local] / [remote] 为当前状态
/// （相对路径 → 签名）。只有「另一端自上次同步后未变」才会传播删除，
/// 修改永远优先于删除。
///
/// [skip] 中的路径及其子项不处理（上传中的占位文件、符号链接等），
/// 且其上级文件夹不会被删除。
///
/// 返回顺序即执行顺序：先删除（子项先于上级），再新建 / 传输（上级先于子项）。
List<SyncAction> planSync({
  required Map<String, SyncPair> base,
  required Map<String, String> local,
  required Map<String, String> remote,
  Set<String> skip = const {},
}) {
  final paths = {...local.keys, ...remote.keys, ...skip}.toList()..sort();
  final blocked = {...skip};
  final clashes = <SyncAction>[];
  for (final p in paths) {
    if (blocked.contains(syncParent(p))) {
      blocked.add(p);
    } else if (!blocked.contains(p) &&
        local[p] != null &&
        remote[p] != null &&
        (local[p] == syncDir) != (remote[p] == syncDir)) {
      clashes.add((op: SyncOp.clash, path: p));
      blocked.add(p);
    }
  }

  final deletes = <SyncAction>[];
  final others = <SyncAction>[];
  // 仍有内容、不可删除的文件夹
  final keep = <String>{};
  // 逆序遍历：子项总是先于上级，上级据此判断自己能否删除
  for (final p in paths.reversed) {
    final op = blocked.contains(p)
        ? null
        : _decide(base[p], local[p], remote[p], keep.contains(p));
    if (op == SyncOp.deleteLocal || op == SyncOp.deleteRemote) {
      deletes.add((op: op!, path: p));
      continue;
    }
    keep.add(syncParent(p));
    if (op != null) others.add((op: op, path: p));
  }
  return [...deletes, ...others.reversed, ...clashes];
}

SyncOp? _decide(SyncPair? base, String? local, String? remote, bool keep) {
  if (local == syncDir || remote == syncDir) {
    if (local == remote) return null;
    if (remote == null) {
      return base?.local == syncDir && !keep
          ? SyncOp.deleteLocal
          : SyncOp.mkdirRemote;
    }
    return base?.remote == syncDir && !keep
        ? SyncOp.deleteRemote
        : SyncOp.mkdirLocal;
  }
  final localChanged = local != base?.local;
  final remoteChanged = remote != base?.remote;
  if (!localChanged && !remoteChanged) return null;
  if (local == null) {
    return remoteChanged ? SyncOp.download : SyncOp.deleteRemote;
  }
  if (remote == null) {
    return localChanged ? SyncOp.upload : SyncOp.deleteLocal;
  }
  if (localChanged && remoteChanged) return SyncOp.merge;
  return localChanged ? SyncOp.upload : SyncOp.download;
}
