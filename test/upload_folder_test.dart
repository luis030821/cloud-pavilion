import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/page/tools/upload_plan.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HttpServer server;
  late Directory tmp;
  late Directory root;
  final log = <String>[];
  // 创建时返回 40004 的目录 URI
  var refused = '';

  setUp(() async {
    HttpOverrides.global = null;
    log.clear();
    refused = '';
    tmp = await Directory.systemTemp.createTemp('folder');
    root = await Directory('${tmp.path}/my photos').create();
    await Directory('${root.path}/sub/deeper').create(recursive: true);
    await Directory('${root.path}/empty').create();
    await File('${root.path}/a.txt').writeAsString('a');
    await File('${root.path}/sub/deeper/b.txt').writeAsString('bb');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      final res = req.response;
      Object data = {};
      var code = 0;
      if (req.method == 'POST') {
        final uri = jsonDecode(body)['uri'] as String;
        log.add('mkdir $uri');
        if (uri == refused) code = 40004;
      } else {
        final uri = req.uri.queryParameters['uri']!;
        log.add('list $uri');
        data = {
          'files': [
            if (uri.endsWith('deeper')) {'name': 'b.txt', 'type': 0}
          ]
        };
      }
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode({'code': code, 'data': data}));
      await res.close();
    });
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${server.port}'});
    FlutterSecureStorage.setMockInitialValues({});
  });
  tearDown(() async {
    await server.close(force: true);
    await tmp.delete(recursive: true);
  });

  const top = 'cloudreve://my/my%20photos';

  test('先建目录（父在前、含空目录），再按相对路径排队；子目录内重名照样处理', () async {
    final tree = await prepareFolders('cloudreve://my', [root.path]);
    final made = log.map((l) => l.substring(6)).toList();
    expect(made.first, top);
    expect(made, unorderedEquals([top, '$top/sub', '$top/empty', '$top/sub/deeper']));
    expect(made.indexOf('$top/sub'), lessThan(made.indexOf('$top/sub/deeper')));

    var questions = 0;
    final planned = await planUploads('cloudreve://my', tree.files,
        (name, {required canReplace, required remaining}) async {
      questions++;
      return (choice: ConflictChoice.keepBoth, all: true);
    });
    expect(planned.map((p) => p.uri),
        unorderedEquals(['$top/a.txt', '$top/sub/deeper/b%20(1).txt']));
    expect(questions, 1);
    expect(log.indexWhere((l) => l.startsWith('list')),
        greaterThan(log.lastIndexWhere((l) => l.startsWith('mkdir'))));
  });

  test('建不了的目录连同内容跳过并报告', () async {
    refused = '$top/sub';
    final tree = await prepareFolders('cloudreve://my', [root.path]);
    expect(tree.error, isNotNull);
    expect(tree.files.map((f) => f.name), ['a.txt']);
    expect(log, isNot(contains('mkdir $top/sub/deeper')));
  });

  test('不跟随符号链接，读不了的条目只计数', () async {
    final outside = await Directory('${tmp.path}/outside').create();
    await File('${outside.path}/secret.txt').writeAsString('x');
    await Link('${root.path}/dirlink').create(outside.path);
    await Link('${root.path}/filelink').create('${outside.path}/secret.txt');
    final locked = File('${root.path}/locked.txt')..writeAsStringSync('x');
    await Process.run('chmod', ['000', locked.path]);

    final scan = await scanFolder(root);
    expect(scan.files.map((f) => f.name), unorderedEquals(['a.txt', 'b.txt']));
    expect(scan.dirs, isNot(contains('my photos/dirlink')));
    expect(scan.unreadable, 1);
  }, skip: Platform.isWindows);
}
