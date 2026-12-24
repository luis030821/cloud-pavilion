import 'dart:io';

import 'package:cloudpavilion/util/TrayIcon.dart';
import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';

/// 模拟任务栏中的托盘服务
class _Watcher extends DBusObject {
  final items = <String>[];
  _Watcher() : super(DBusObjectPath('/StatusNotifierWatcher'));

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    items.add(call.values.single.asString());
    return DBusMethodSuccessResponse();
  }
}

void main() {
  test('托盘晚于应用启动或重启时都会注册；菜单与点击可用', () async {
    final server = DBusServer();
    final address =
        await server.listenAddress(DBusAddress.unix(dir: Directory.systemTemp));
    final app = DBusClient(address), bar = DBusClient(address);
    addTearDown(() async {
      await app.close();
      await bar.close();
      await server.close();
    });
    final log = <String>[];
    await registerTray(app,
        onActivate: () => log.add('activate'),
        entries: () => [
              (label: 'Abrir', onClick: () => log.add('open')),
              (label: 'Salir', onClick: () => log.add('quit')),
            ]);

    final watcher = _Watcher();
    await bar.registerObject(watcher);
    for (var i = 1; i <= 2; i++) {
      await bar.requestName('org.kde.StatusNotifierWatcher');
      await Future.doWhile(() async {
        await Future.delayed(const Duration(milliseconds: 10));
        return watcher.items.length < i;
      }).timeout(const Duration(seconds: 5));
      await bar.releaseName('org.kde.StatusNotifierWatcher');
    }

    final name = watcher.items.last;
    final item = DBusRemoteObject(bar,
        name: name, path: DBusObjectPath('/StatusNotifierItem'));
    final menuPath =
        await item.getProperty('org.kde.StatusNotifierItem', 'Menu');
    await item.callMethod('org.kde.StatusNotifierItem', 'Activate',
        [const DBusInt32(0), const DBusInt32(0)]);

    const menuInterface = 'com.canonical.dbusmenu';
    final menu =
        DBusRemoteObject(bar, name: name, path: menuPath.asObjectPath());
    final layout = await menu.callMethod(menuInterface, 'GetLayout',
        [const DBusInt32(0), const DBusInt32(-1), DBusArray.string(const [])],
        replySignature: DBusSignature('u(ia{sv}av)'));
    final labels = [
      for (final c in layout.values[1].asStruct()[2].asVariantArray())
        c.asStruct()[1].asStringVariantDict()['label']!.asString()
    ];
    expect(labels, ['Abrir', 'Salir']);
    for (final type in ['opened', 'clicked']) {
      await menu.callMethod(menuInterface, 'Event', [
        const DBusInt32(2),
        DBusString(type),
        const DBusVariant(DBusInt32(0)),
        const DBusUint32(0),
      ]);
    }
    expect(log, ['activate', 'quit']);
  });
}
