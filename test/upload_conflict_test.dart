import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/model/UploadTaskModel.dart';
import 'package:cloudpavilion/page/tools/upload_plan.dart';
import 'package:cloudpavilion/util/UploadManager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manager = UploadManager.instance;
  late HttpServer server;
  late Directory tmp;
  late File source;
  final created = <Map>[];
  // 远端目录内容；分两页返回以覆盖翻页
  late List<Map<String, Object>> remote;
  // 创建上传会话时返回的业务码
  var code = 0;

  Map<String, Object> entry(String name, {int type = 0, String entity = ''}) =>
      {'name': name, 'type': type, 'primary_entity': entity};

  setUp(() async {
    HttpOverrides.global = null;
    created.clear();
    manager.tasks.clear();
    code = 0;
    remote = [
      entry('a.txt', entity: 'e1'),
      entry('a (1).txt'),
      entry('docs', type: 1),
    ];
    tmp = await Directory.systemTemp.createTemp('conflict');
    source = await File('${tmp.path}/a.txt').writeAsString('abc');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      final res = req.response;
      Object data = {};
      var status = 0;
      if (req.method == 'GET') {
        final second = req.uri.queryParameters['next_page_token'] == 'p2';
        data = {
          'files': second ? remote.skip(1).toList() : remote.take(1).toList(),
          'pagination': {if (!second) 'next_token': 'p2'},
        };
      } else if (req.method == 'PUT') {
        created.add(jsonDecode(body));
        status = code;
        data = {'session_id': 's', 'chunk_size': 0, 'expires': 4000000000};
      }
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode({'code': status, 'data': data}));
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

  UploadFile file(String name) =>
      (name: name, path: source.path, size: 3, bytes: null, dir: '');

  final asked = <(String, bool, int)>[];
  AskConflict answer(ConflictChoice choice, {bool all = false}) {
    asked.clear();
    return (name, {required canReplace, required remaining}) async {
      asked.add((name, canReplace, remaining));
      return (choice: choice, all: all);
    };
  }

  Future<List<PlannedUpload>> plan(List<String> names, AskConflict ask) =>
      planUploads('cloudreve://my', names.map(file).toList(), ask);

  Future<void> settled(UploadTaskModel task) async {
    while (task.status == UploadStatus.uploading) {
      await Future.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<UploadTaskModel> start(PlannedUpload p) async {
    await manager.startUpload(
        name: p.name,
        uri: p.uri,
        sourcePath: source.path,
        size: 3,
        previous: p.previous);
    await settled(manager.tasks.last);
    return manager.tasks.last;
  }

  test('覆盖：以新版本上传，带上当前版本 ID', () async {
    final p = (await plan(['a.txt'], answer(ConflictChoice.replace))).single;
    await start(p);
    expect(created.single['uri'], 'cloudreve://my/a.txt');
    expect(created.single['entity_type'], 'version');
    expect(created.single['previous'], 'e1');
  });

  test('保留两者：取空闲名称（含后续分页与同批文件）', () async {
    final planned = await plan(
        ['a.txt', 'a (2).txt', 'a (2).txt'], answer(ConflictChoice.keepBoth));
    expect(planned.map((p) => p.name),
        ['a (3).txt', 'a (2).txt', 'a (2) (1).txt']);
    expect(planned.map((p) => p.previous), everyElement(isNull));
  });

  test('跳过并应用到全部：只问一次，不入队重名文件', () async {
    final planned = await plan(['a.txt', 'a (1).txt', 'new.txt'],
        answer(ConflictChoice.skip, all: true));
    expect(planned.map((p) => p.name), ['new.txt']);
    expect(asked, [('a.txt', true, 2)]);
  });

  test('同名文件夹绝不被覆盖，「全部覆盖」也要重新询问', () async {
    final planned = await plan(
        ['a.txt', 'docs'], answer(ConflictChoice.replace, all: true));
    expect(planned.map((p) => p.name), ['a.txt']);
    expect(asked, [('a.txt', true, 2), ('docs', false, 1)]);
  });

  test('上传时才发现重名：任务保留说明，重试时可选择覆盖', () async {
    code = 40004;
    final task = await start((
      file: file('a.txt'),
      name: 'a.txt',
      uri: 'cloudreve://my/a.txt',
      previous: null
    ));
    expect(task.status, UploadStatus.failed);
    expect(task.error, l10n.uploadNameConflict);
    final saved = UploadTaskModel.fromJson(
        jsonDecode(jsonEncode(task.toJson())));
    expect(saved.conflict, isTrue);

    code = 0;
    await retryUpload(task, answer(ConflictChoice.replace));
    await settled(task);
    expect(task.status, UploadStatus.finished);
    expect(task.conflict, isFalse);
    expect(created.last['previous'], 'e1');
    expect(UploadTaskModel.fromJson(task.toJson()).previous, 'e1');
  });

  test('重试时保留两者会改名；跳过会移除任务', () async {
    code = 40004;
    PlannedUpload p() => (
          file: file('a.txt'),
          name: 'a.txt',
          uri: 'cloudreve://my/a.txt',
          previous: null
        );
    final kept = await start(p());
    code = 0;
    await retryUpload(kept, answer(ConflictChoice.keepBoth));
    await settled(kept);
    expect(kept.name, 'a (2).txt');
    expect(created.last['uri'], 'cloudreve://my/a%20(2).txt');

    code = 40004;
    final skipped = await start(p());
    await retryUpload(skipped, answer(ConflictChoice.skip));
    expect(manager.tasks, [kept]);
  });

  test('旧版任务记录仍可读取', () {
    final task = UploadTaskModel.fromJson({'name': 'x', 'status': 'failed'});
    expect(task.previous, isNull);
    expect(task.conflict, isFalse);
  });

  testWidgets('弹窗：与文件夹重名时不提供覆盖', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      context = c;
      return const SizedBox();
    })));
    final result =
        conflictDialog(context)('docs', canReplace: false, remaining: 2);
    await tester.pumpAndSettle();
    expect(find.text(l10n.replaceFile), findsNothing);
    await tester.tap(find.text(l10n.applyToAll(2)));
    await tester.tap(find.text(l10n.keepBoth));
    await tester.pumpAndSettle();
    expect(await result, (choice: ConflictChoice.keepBoth, all: true));
  });
}
