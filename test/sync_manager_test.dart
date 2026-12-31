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
