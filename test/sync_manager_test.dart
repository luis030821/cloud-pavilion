import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/util/SyncManager.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 真实的 [SyncManager] 对着本机假服务端与临时目录跑
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manager = SyncManager.instance;
  const root = 'cloudreve://my/Computer/pc/Docs';
  late HttpServer server;
  late Directory tmp;
  late String account;
  late SyncFolder folder;

  /// 云端内容：相对路径 → 是否文件夹（文件内容固定为其路径）
  final remote = <String, bool>{};

  String rel(String uri) => uri == root
      ? ''
      : uri.substring(root.length + 1).split('/').map(Uri.decodeComponent).join('/');

  Map<String, dynamic> item(String p) => {
        'type': remote[p]! ? 1 : 0,
        'name': p.split('/').last,
        'size': remote[p]! ? 0 : utf8.encode(p).length,
        'primary_entity': remote[p]! ? '' : 'e-$p',
      };

  Future<void> handle(HttpRequest req) async {
    final res = req.response;
    final path = req.uri.path;
    if (path.startsWith('/f/')) {
      res.add(utf8.encode(Uri.decodeComponent(path.substring(3))));
      return res.close();
    }
    Object? data = {};
    var code = 0;
    final body = await utf8.decoder.bind(req).join();
    if (path == '/api/v4/file' && req.method == 'GET') {
      final dir = rel(req.uri.queryParameters['uri']!);
      data = {
        'files': [
          for (final p in remote.keys)
            if ((p.contains('/') ? p.substring(0, p.lastIndexOf('/')) : '') ==
                dir)
              item(p)
        ]
      };
    } else if (path == '/api/v4/file' && req.method == 'DELETE') {
      for (final uri in jsonDecode(body)['uris'] as List) {
        final p = rel(uri as String);
        remote.removeWhere((k, _) => k == p || k.startsWith('$p/'));
      }
    } else if (path == '/api/v4/file/create') {
      remote[rel(jsonDecode(body)['uri'] as String)] = true;
    } else if (path == '/api/v4/file/info') {
      final p = rel(req.uri.queryParameters['uri']!);
      remote.containsKey(p) ? data = item(p) : code = 40016;
    } else if (path == '/api/v4/file/url') {
      final p = rel((jsonDecode(body)['uris'] as List).single as String);
      data = {
        'urls': [
          {
            'url':
                'http://127.0.0.1:${server.port}/f/${Uri.encodeComponent(p)}'
          }
        ]
      };
    } else {
      code = 404;
    }
    res.headers.contentType = ContentType.json;
    res.write(jsonEncode({'code': code, 'data': data}));
    await res.close();
  }

  File local(String p) => File('${folder.localPath}/$p');

  /// 两端各放一份相同内容并写入快照，即「已同步」状态
  Future<void> synced(Iterable<String> files,
      {Iterable<String> dirs = const []}) async {
    final entries = <String, List<String>>{};
    for (final d in dirs) {
      await Directory('${folder.localPath}/$d').create(recursive: true);
      remote[d] = true;
      entries[d] = ['dir', 'dir'];
    }
    for (final p in files) {
      await local(p).create(recursive: true);
      await local(p).writeAsString(p);
      remote[p] = false;
      entries[p] = [
        localSig(await local(p).stat()),
        'e-$p|${utf8.encode(p).length}'
      ];
    }
    await local('.cloudpavilion/state.json').create(recursive: true);
    await local('.cloudpavilion/state.json').writeAsString(
        jsonEncode({'id': '$account|$root', 'entries': entries}));
  }

  setUp(() async {
    HttpOverrides.global = null;
    FlutterSecureStorage.setMockInitialValues({});
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(handle);
    final base = 'http://127.0.0.1:${server.port}';
    SharedPreferences.setMockInitialValues(
        {'isLogin': true, 'CurrentBaseUrl': base, 'currentUserName': 'u'});
    account = '$base|u';
    remote.clear();
    tmp = await Directory.systemTemp.createTemp('sync_test');
    folder = SyncFolder(tmp.path, root);
    manager.folders
      ..clear()
      ..add(folder);
  });

  tearDown(() async {
    manager.folders.clear();
    await server.close(force: true);
    await tmp.delete(recursive: true);
  });

  group('批量删除保护', () {
    final names = [for (var i = 0; i < 40; i++) 'f$i'];

    Future<int> localCount() async {
      var n = 0;
      for (final p in names) {
        if (await local(p).exists()) n++;
      }
      return n;
    }

    test('超过阈值时整轮不执行；确认后执行一次', () async {
      await synced(names);
      for (final p in names.take(25)) {
        remote.remove(p);
      }
      // 暂停时同一轮里的其它操作也不执行
      remote['new'] = false;

      await manager.syncNow();
      expect(folder.pendingDeletes, hasLength(25));
      expect(folder.error, isNull);
      expect(await localCount(), 40);
      expect(await local('new').exists(), isFalse);
      // 周期性复查同样不删
      await manager.syncNow();
      expect(await localCount(), 40);

      await manager.confirmDeletes(folder, folder.pendingDeletes!);
      expect(folder.pendingDeletes, isNull);
      expect(await localCount(), 15);
      expect(await local('new').exists(), isTrue);
    });

    test('确认不授权之后更大的批量删除', () async {
      await synced(names);
      for (final p in names.take(25)) {
        remote.remove(p);
      }
      await manager.syncNow();
      final plan = folder.pendingDeletes!;
      for (final p in names.skip(25).take(10)) {
        remote.remove(p);
      }

      await manager.confirmDeletes(folder, plan);
      expect(folder.pendingDeletes, hasLength(35));
      expect(await localCount(), 40);
    });

    test('确认只管用一次', () async {
      await synced(names);
      for (final p in names.take(25)) {
        remote.remove(p);
      }
      await manager.syncNow();
      final plan = folder.pendingDeletes!;
      await manager.confirmDeletes(folder, plan);

      // 同样的文件重新同步后又全部从云端消失
      await synced(names);
      for (final p in names.take(25)) {
        remote.remove(p);
      }
      await manager.syncNow();
      expect(folder.pendingDeletes, plan);
      expect(await localCount(), 40);
    });

    test('文件回来后自动解除暂停', () async {
      await synced(names);
      final saved = Map.of(remote);
      remote.clear();
      await manager.syncNow();
      expect(folder.pendingDeletes, hasLength(40));

      remote.addAll(saved);
      await manager.syncNow();
      expect(folder.pendingDeletes, isNull);
      expect(await localCount(), 40);
    });

    test('本地清空时云端一个也不删', () async {
      await synced(names);
      for (final p in names) {
        await local(p).delete();
      }
      await manager.syncNow();
      expect(folder.pendingDeletes, hasLength(40));
      expect(remote, hasLength(40));
    });

    for (final (total, deleted, dirs, paused) in [
      (20, 20, 0, false), // 不超过 20 个
      (42, 21, 0, false), // 不超过一半
      (41, 21, 0, true),
      (20, 20, 5, false), // 文件夹不计入 20
      (41, 21, 30, true), // 也不计入总数
    ]) {
      test('共 $total 个文件、$dirs 个文件夹，删 $deleted 个文件', () async {
        final files = [for (var i = 0; i < total; i++) 'f$i'];
        final folders = [for (var i = 0; i < dirs; i++) 'd$i'];
        await synced(files, dirs: folders);
        for (final p in [...files.take(deleted), ...folders]) {
          remote.remove(p);
        }
        await manager.syncNow();
        expect(folder.pendingDeletes != null, paused);
        expect(await local('f0').exists(), paused);
      });
    }
  });

  group('排除项', () {
    test('两端都不处理；同步过后才排除也不删除；取消排除后合并', () async {
      await synced(['a', 'node_modules/x', 'sub/node_modules/y'],
          dirs: ['node_modules', 'sub', 'sub/node_modules']);
      folder.exclude = ['node_modules'];
      // 排除后两端各自变化
      await local('node_modules/x').delete();
      remote.remove('sub/node_modules/y');
      await local('node_modules/up').writeAsString('1');
      remote['node_modules/down'] = false;

      await manager.syncNow();
      expect(folder.error, isNull);
      expect(remote.keys, contains('node_modules/x'));
      expect(await local('sub/node_modules/y').exists(), isTrue);
      expect(remote.keys, isNot(contains('node_modules/up')));
      expect(await local('node_modules/down').exists(), isFalse);

      // 取消排除：单边的文件合并回另一端，而不是按旧快照删除
      await local('node_modules/up').delete();
      await local('sub/node_modules/y').delete();
      remote['sub/node_modules/y'] = false;
      folder.exclude = [];
      await manager.syncNow();
      expect(folder.error, isNull);
      expect(await local('node_modules/x').exists(), isTrue);
      expect(await local('node_modules/down').exists(), isTrue);
      expect(await local('sub/node_modules/y').exists(), isTrue);
    });

    test('含排除内容的文件夹不会被删除', () async {
      await synced(['d/f', 'd/.git'], dirs: ['d']);
      folder.exclude = ['.git'];
      remote.removeWhere((k, _) => k == 'd' || k.startsWith('d/'));
      // 只验证删除方向，重建云端文件夹由计划层覆盖
      await manager.syncNow();
      expect(await local('d/.git').exists(), isTrue);
      expect(await local('d/f').exists(), isFalse);
    });

    test('旧版保存的数据没有排除字段', () {
      final old = SyncFolder.fromJson({'local': '/a', 'remote': 'r'});
      expect(old.exclude, isEmpty);
      old.exclude = ['.git'];
      expect(SyncFolder.fromJson(old.toJson()).exclude, ['.git']);
    });
  });

  group('回收目录清理', () {
    String stamp(int daysAgo) => DateTime.now()
        .subtract(Duration(days: daysAgo))
        .millisecondsSinceEpoch
        .toString();
    Directory trash(String name) =>
        Directory('${folder.localPath}/.cloudpavilion/trash/$name');

    test('只删超过 30 天的时间戳目录', () async {
      await synced(['a']);
      final old = stamp(31);
      final keep = [stamp(29), '2023', 'my stuff', 'old-$old'];
      for (final name in [old, ...keep]) {
        await File('${trash(name).path}/x').create(recursive: true);
      }
      final file = File(trash(stamp(40)).path);
      await file.create();

      await manager.syncNow();

      expect(folder.error, isNull);
      expect(await trash(old).exists(), isFalse);
      for (final name in keep) {
        expect(await trash(name).exists(), isTrue, reason: name);
      }
      expect(await file.exists(), isTrue);
    });

    test('清理失败不影响同步结果', () async {
      await synced(['a']);
      final locked = trash(stamp(31));
      await File('${locked.path}/x').create(recursive: true);
      await Process.run('chmod', ['500', locked.path]);
      addTearDown(() => Process.runSync('chmod', ['700', locked.path]));

      await manager.syncNow();

      expect(folder.error, isNull);
      expect(folder.lastSync, isNotNull);
    }, skip: Platform.isWindows);
  });
}
