import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/util/SyncPlan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const d = syncDir;

  List<String> plan(
    Map<String, SyncPair> base,
    Map<String, String> local,
    Map<String, String> remote, [
    Set<String> skip = const {},
  ]) =>
      planSync(base: base, local: local, remote: remote, skip: skip)
          .map((a) => '${a.op.name} ${a.path}')
          .toList();

  SyncPair pair(String l, String r) => (local: l, remote: r);
  final synced = {'f': pair('l1', 'r1')};

  test('首次同步取并集，不删除任何内容', () {
    expect(plan({}, {'a': d, 'a/x': '1', 'c': '1'}, {'b': d, 'b/y': '1', 'c': '2'}), [
      'mkdirRemote a',
      'upload a/x',
      'mkdirLocal b',
      'download b/y',
      'merge c',
    ]);
  });

  test('单个文件的修改 / 删除组合', () {
    expect(plan(synced, {'f': 'l1'}, {'f': 'r1'}), isEmpty);
    expect(plan(synced, {'f': 'l2'}, {'f': 'r1'}), ['upload f']);
    expect(plan(synced, {'f': 'l1'}, {'f': 'r2'}), ['download f']);
    expect(plan(synced, {'f': 'l2'}, {'f': 'r2'}), ['merge f']);
    expect(plan(synced, {}, {'f': 'r1'}), ['deleteRemote f']);
    expect(plan(synced, {'f': 'l1'}, {}), ['deleteLocal f']);
    // 修改优先于删除
    expect(plan(synced, {}, {'f': 'r2'}), ['download f']);
    expect(plan(synced, {'f': 'l2'}, {}), ['upload f']);
  });

  final tree = {
    'a': pair(d, d),
    'a/b': pair(d, d),
    'a/b/x': pair('l1', 'r1'),
  };

  test('删除文件夹：子项先于上级', () {
    expect(plan(tree, {'a': d, 'a/b': d, 'a/b/x': 'l1'}, {}),
        ['deleteLocal a/b/x', 'deleteLocal a/b', 'deleteLocal a']);
    expect(plan(tree, {}, {'a': d, 'a/b': d, 'a/b/x': 'r1'}),
        ['deleteRemote a/b/x', 'deleteRemote a/b', 'deleteRemote a']);
  });

  test('文件夹已被删除但另一端有新内容：保留并重建', () {
    expect(
        plan(tree, {'a': d, 'a/b': d, 'a/b/x': 'l1', 'a/b/new': '1'}, {}), [
      'deleteLocal a/b/x',
      'mkdirRemote a',
      'mkdirRemote a/b',
      'upload a/b/new',
    ]);
  });

  test('跳过项不处理，且其上级不会被删除', () {
    expect(
        plan(tree, {}, {'a': d, 'a/b': d, 'a/b/x': 'r1'}, {'a/b/uploading'}),
        ['deleteRemote a/b/x', 'mkdirLocal a', 'mkdirLocal a/b']);
    expect(plan({}, {}, {'link': d, 'link/x': '1'}, {'link'}), isEmpty);
  });

  test('文件与文件夹同名：只报告，不触碰子项', () {
    expect(plan(synced, {'f': d, 'f/x': '1'}, {'f': 'r1'}), ['clash f']);
    // 本地把文件换成了同名文件夹，云端已删除原文件：上传而非删除
    expect(plan(synced, {'f': d, 'f/x': '1'}, {}),
        ['mkdirRemote f', 'upload f/x']);
  });

  test('文件出现新版本后丢弃旧直链', () {
    addTearDown(FileApi.clearUrlCacheForTest);
    final exp = DateTime.now().millisecondsSinceEpoch + 60000;
    const url = 'http://s/api/v4/file/content/v1/0/a?sign=x';
    FileApi.writeUrlCacheForTest('s|cloudreve://my/a|true', url, exp);
    FileApi.dropStaleUrls([
      {'path': 'cloudreve://my/a', 'primary_entity': 'v1'}
    ]);
    expect(FileApi.readUrlCacheForTest('s|cloudreve://my/a|true'), url);
    FileApi.dropStaleUrls([
      {'path': 'cloudreve://my/a', 'primary_entity': 'v2'}
    ]);
    expect(FileApi.readUrlCacheForTest('s|cloudreve://my/a|true'), isNull);
  });
}
