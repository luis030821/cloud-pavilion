import 'dart:io';

import 'package:cloudpavilion/util/Updater.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('picks the platform package only when GitHub gives its sha256', () {
    Map asset(String name, [String? digest = 'sha256:abc']) => {
          'name': name,
          'browser_download_url': 'https://example.com/$name',
          'digest': digest,
        };
    final data = {
      'assets': [asset('a-windows-x64.zip', null), asset('a-linux-x64.tar.gz')]
    };

    expect(Updater.asset(data, windows: false)?.sha256, 'abc');
    expect(Updater.asset(data, windows: true), isNull);
    expect(
        Updater.asset({
          'assets': [asset('a-windows-x64.zip')]
        }, windows: true)
            ?.url,
        'https://example.com/a-windows-x64.zip');
    expect(
        Updater.asset({
          'assets': [
            {...asset('a-linux-x64.tar.gz'), 'browser_download_url': 'http://x'}
          ]
        }, windows: false),
        isNull);
    expect(Updater.asset({}, windows: false), isNull);
  });

  test('installs after the app exits and keeps unrelated files', () async {
    final root = await Directory.systemTemp.createTemp('updater test ');
    addTearDown(() => root.delete(recursive: true));
    final stage = await Directory('${root.path}/stage').create();
    final target = await Directory('${root.path}/target').create();
    final app = File('${target.path}/app')..writeAsStringSync('old');
    final other = File('${target.path}/notes.txt')..writeAsStringSync('mine');
    File('${stage.path}/app').writeAsStringSync('new');
    final running = await Process.start('sleep', ['30']);

    await Updater.installAfterExit(stage,
        relaunch: false, target: target, processId: running.pid);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(app.readAsStringSync(), 'old');

    running.kill();
    await running.exitCode;
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    expect(app.readAsStringSync(), 'new');
    expect(other.readAsStringSync(), 'mine');
  }, skip: !Platform.isLinux);

  test('relaunches the updated executable', () async {
    final root = await Directory.systemTemp.createTemp('updater test ');
    addTearDown(() => root.delete(recursive: true));
    final stage = await Directory('${root.path}/stage').create();
    final target = await Directory('${root.path}/target').create();
    File('${stage.path}/app')
        .writeAsStringSync('#!/bin/sh\necho new > "\$CP_DST/ran"\n');
    await Process.run('chmod', ['+x', '${stage.path}/app']);
    final exited = await Process.start('true', []);
    await exited.exitCode;

    await Updater.installAfterExit(stage,
        relaunch: true,
        target: target,
        executable: '${target.path}/app',
        processId: exited.pid);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(File('${target.path}/ran').readAsStringSync(), 'new\n');
  }, skip: !Platform.isLinux);

  test('downloads and unpacks only a package matching its sha256', () async {
    final root = await Directory.systemTemp.createTemp('updater test ');
    addTearDown(() => root.delete(recursive: true));
    final exe = Platform.resolvedExecutable.split('/').last;
    File('${root.path}/$exe').writeAsStringSync('new');
    await Process.run('tar', ['-czf', 'pkg.tar.gz', exe],
        workingDirectory: root.path);
    var bytes = File('${root.path}/pkg.tar.gz').readAsBytesSync();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((r) => r.response
      ..add(bytes)
      ..close());
    final url = 'http://127.0.0.1:${server.port}/pkg';

    final stage = await Updater.download(
        Dio(), (url: url, sha256: sha256.convert(bytes).toString()));
    addTearDown(() => stage.parent.delete(recursive: true));

    expect(File('${stage.path}/$exe').readAsStringSync(), 'new');
    await expectLater(Updater.download(Dio(), (url: url, sha256: '00')),
        throwsA(isA<FileSystemException>()));

    // Right checksum, but the archive does not contain the app.
    await Process.run(
        'tar', ['-czf', 'pkg.tar.gz', '--transform=s/.*/other/', exe],
        workingDirectory: root.path);
    bytes = File('${root.path}/pkg.tar.gz').readAsBytesSync();
    await expectLater(
        Updater.download(
            Dio(), (url: url, sha256: sha256.convert(bytes).toString())),
        throwsA(isA<FileSystemException>()));
  }, skip: !Platform.isLinux);
}
