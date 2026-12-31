import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/util/AuthState.dart';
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

  /// 事件流：为 false 时模拟未开启推送的服务端
  var events = false;
  final streams = <Socket>[];
  final closed = <Socket>[];
  final clientIds = <String?>[];
  var lists = 0;

  Future<void> send(Socket socket, String name) async {
    socket.write('event:$name\ndata:null\n\n');
    await socket.flush();
  }

  Future<void> handle(HttpRequest req) async {
    final res = req.response;
    final path = req.uri.path;
    if (path == '/api/v4/file/events' && events) {
      clientIds.add(req.headers.value('X-Cr-Client-Id'));
      // 取走裸套接字：只有这样才能察觉客户端断开
      final socket = await res.detachSocket(writeHeaders: false);
      socket.listen((_) {},
          onDone: () => closed.add(socket), onError: (_) => closed.add(socket));
      streams.add(socket);
      socket.write('HTTP/1.1 200 OK\r\n'
          'content-type: text/event-stream\r\n'
          'connection: close\r\n\r\n');
      return send(socket, 'subscribed');
    }
    if (path.startsWith('/f/')) {
      res.add(utf8.encode(Uri.decodeComponent(path.substring(3))));
      return res.close();
    }
    Object? data = {};
    var code = 0;
    final body = await utf8.decoder.bind(req).join();
    if (path == '/api/v4/file' && req.method == 'GET') {
      lists++;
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
    events = false;
    streams.clear();
    closed.clear();
    clientIds.clear();
    lists = 0;
    AuthState.isLoggedIn.value = true;
    tmp = await Directory.systemTemp.createTemp('sync_test');
    folder = SyncFolder(tmp.path, root);
    manager.folders
      ..clear()
      ..add(folder);
  });

  tearDown(() async {
    AuthState.isLoggedIn.value = false;
    manager.folders.clear();
    for (final s in streams) {
      s.destroy();
    }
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

    test('排除的文件不计入批量删除的总数', () async {
      final files = [for (var i = 0; i < 30; i++) 'f$i'];
      await synced([...files, for (var i = 0; i < 30; i++) 'skip/$i'],
          dirs: ['skip']);
      folder.exclude = ['skip'];
      for (final p in files.take(25)) {
        remote.remove(p);
      }
      await manager.syncNow();
      expect(folder.pendingDeletes, hasLength(25));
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

  group('事件推送', () {
    Future<void> until(bool Function() done, [String? what]) async {
      final end = DateTime.now().add(const Duration(seconds: 10));
      while (!done()) {
        if (DateTime.now().isAfter(end)) fail('超时：$what');
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }

    /// 走真实入口：读出持久化的文件夹并订阅，等首轮及订阅补同步结束
    Future<void> open() async {
      await synced(['a']);
      await (await SharedPreferences.getInstance()).setString(
          'syncFolders_$account', jsonEncode([folder.toJson()]));
      await manager.switchAccount();
      folder = manager.folders.single;
      await until(() => folder.lastSync != null, '首轮同步');
      if (events) {
        await until(() => streams.isNotEmpty, '订阅');
        await Future<void>.delayed(const Duration(seconds: 3));
      }
    }

    test('事件只触发一次同步，内容从服务端重新读取', () async {
      events = true;
      await open();
      expect(clientIds.single,
          matches(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'));
      final before = lists;
      remote['b'] = false;
      for (var i = 0; i < 3; i++) {
        await send(streams.single, 'event');
      }
      await send(streams.single, 'keep-alive');
      await until(() => lists > before, '事件触发');
      await Future<void>.delayed(const Duration(seconds: 3));
      expect(lists, before + 1);
      expect(await local('b').readAsString(), 'b');
    });

    test('连通时定时轮只在本地有变化时访问云端', () async {
      events = true;
      await open();
      var before = lists;
      await manager.syncNow(periodic: true);
      expect(lists, before);

      await local('a').delete();
      await manager.syncNow(periodic: true);
      expect(lists, before + 1);
      expect(remote, isEmpty);

      // 超过 15 分钟仍全量核对
      before = lists;
      folder.lastSync =
          DateTime.now().subtract(const Duration(minutes: 16));
      await manager.syncNow(periodic: true);
      expect(lists, before + 1);
    });

    test('服务端不支持时定时轮照旧全量扫描', () async {
      await open();
      final before = lists;
      await manager.syncNow(periodic: true);
      expect(lists, before + 1);
    });

    test('失败的一轮之后，事件不会立即重试', () async {
      events = true;
      await open();
      // 上传接口返回 404，模拟持续失败的上传（它同样会让服务端产生事件）
      await local('new').writeAsString('1');
      await manager.syncNow();
      expect(folder.error, isNotNull);
      final before = lists;
      await send(streams.single, 'event');
      await Future<void>.delayed(const Duration(seconds: 3));
      expect(lists, before);
    });

    for (final (name, stop) in <(String, Future<void> Function())>[
      ('移除文件夹', () => manager.removeFolder(manager.folders.single)),
      ('登出', () async => AuthState.isLoggedIn.value = false),
      (
        '切换账号',
        () async {
          await (await SharedPreferences.getInstance())
              .setString('currentUserName', 'other');
          await manager.switchAccount();
        }
      ),
    ]) {
      test('$name时断开事件流', () async {
        events = true;
        await open();
        expect(closed, isEmpty);
        await stop();
        await until(() => closed.isNotEmpty, '断开');
      });
    }
  });

  group('Nautilus 角标', () {
    // 用真实的扩展脚本读真实的状态文件（gi 用空壳代替），核对两边签名一致
    Future<List<String>> emblems(List<String> paths) async {
      final r = await Process.run('python3', [
        '-I',
        '-c',
        '''
import runpy, sys, types
gi = types.ModuleType('gi.repository')
gi.Gio = None
gi.GObject = types.SimpleNamespace(GObject=type('O', (), {}))
gi.Nautilus = types.SimpleNamespace(InfoProvider=type('P', (), {}))
sys.modules['gi.repository'] = gi
ext = runpy.run_path(sys.argv[1])
for p in sys.argv[2:]:
    print(ext['emblem_for'](p))
''',
        'assets/nautilus/cloudpavilion.py',
        for (final p in paths)
          p.isEmpty ? folder.localPath : '${folder.localPath}/$p',
      ]);
      expect(r.stderr, '');
      return (r.stdout as String).trim().split('\n');
    }

    test('已同步、待同步、出错、排除', () async {
      await synced(['d/a', 'b', 'skip/c'], dirs: ['d', 'skip']);
      folder.exclude = ['skip'];
      await manager.syncNow();
      expect(await emblems(['', 'd', 'd/a', 'b', 'skip', 'skip/c']),
          ['synced', 'synced', 'synced', 'synced', 'None', 'None']);

      await local('d/a').writeAsString('changed');
      expect(await emblems(['', 'd', 'd/a', 'b']),
          ['pending', 'pending', 'pending', 'synced']);

      // 上传接口在假服务端返回错误
      await manager.syncNow();
      expect(folder.error, isNotNull);
      expect(await emblems(['', 'd', 'd/a', 'b']),
          ['error', 'error', 'error', 'synced']);

      await manager.removeFolder(folder);
      expect(await emblems(['', 'b']), ['None', 'None']);
    }, skip: !Platform.isLinux);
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
