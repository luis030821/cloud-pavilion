import 'dart:io';
import 'dart:ui' show AppExitType;

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'DesktopBackground.dart';
import 'ExternalOpener.dart';
import 'SaveThrottle.dart';
import 'SyncManager.dart';

const _watcher = 'org.kde.StatusNotifierWatcher';
const _itemInterface = 'org.kde.StatusNotifierItem';
const _menuInterface = 'com.canonical.dbusmenu';
final _menuPath = DBusObjectPath('/MenuBar');

typedef TrayEntry = ({String label, VoidCallback onClick});

/// Linux 系统托盘图标（StatusNotifierItem 协议）：窗口隐藏后仍可看到应用在运行
Future<void> startTrayIcon() async {
  try {
    await registerTray(
      DBusClient.session(),
      onActivate: DesktopBackground.showWindow,
      entries: () => [
        (label: l10n.open, onClick: DesktopBackground.showWindow),
        (
          label: l10n.syncNow,
          onClick: () {
            SyncManager.instance.syncNow();
            uploadEdits();
          }
        ),
        (
          label: l10n.quit,
          // required：不经 didRequestAppExit，直接退出
          onClick: () async {
            await SaveThrottle.flushAll();
            await ServicesBinding.instance.exitApplication(AppExitType.required);
          }
        ),
      ],
    );
  } catch (e) {
    // 没有会话总线：仅缺少图标，不影响使用
    debugPrint('tray: $e');
  }
}

@visibleForTesting
Future<void> registerTray(DBusClient bus,
    {required VoidCallback onActivate,
    required List<TrayEntry> Function() entries}) async {
  final name = '$_itemInterface-$pid-1';
  await bus.requestName(name);
  await bus.registerObject(_TrayItem(onActivate));
  await bus.registerObject(_TrayMenu(entries));

  Future<void> register() async {
    try {
      await bus.callMethod(
          destination: _watcher,
          path: DBusObjectPath('/StatusNotifierWatcher'),
          interface: _watcher,
          name: 'RegisterStatusNotifierItem',
          values: [DBusString(name)]);
    } on DBusErrorException catch (_) {
      // 托盘尚未启动：等它出现后再注册
    }
  }

  // 开机时应用可能先于任务栏启动；任务栏重启后也需重新注册
  bus.nameOwnerChanged.listen((e) {
    if (e.name == _watcher && e.newOwner != null) register();
  });
  await register();
}

class _TrayItem extends DBusObject {
  final VoidCallback onActivate;

  _TrayItem(this.onActivate) : super(DBusObjectPath('/StatusNotifierItem'));

  final Map<String, DBusValue> _properties = {
    'Category': const DBusString('ApplicationStatus'),
    'Id': const DBusString('com.cloudpavilion.app'),
    'Title': const DBusString('CloudPavilion'),
    'Status': const DBusString('Active'),
    // shortcut: 依赖图标主题中已安装的应用图标，未安装时需改用 IconPixmap
    'IconName': const DBusString('com.cloudpavilion.app'),
    'ItemIsMenu': const DBusBoolean(false),
    'Menu': _menuPath,
  };

  @override
  List<DBusIntrospectInterface> introspect() => [
        DBusIntrospectInterface(_itemInterface, methods: [
          for (final m in ['Activate', 'SecondaryActivate', 'ContextMenu'])
            DBusIntrospectMethod(m, args: [
              for (final a in ['x', 'y'])
                DBusIntrospectArgument(
                    DBusSignature('i'), DBusArgumentDirection.in_,
                    name: a)
            ]),
        ], properties: [
          for (final p in _properties.entries)
            DBusIntrospectProperty(p.key, p.value.signature,
                access: DBusPropertyAccess.read)
        ])
      ];

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != _itemInterface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch (call.name) {
      case 'Activate' || 'SecondaryActivate':
        onActivate();
        return DBusMethodSuccessResponse();
      default:
        // 右键菜单由任务栏根据 Menu 自行绘制
        return DBusMethodErrorResponse.unknownMethod();
    }
  }

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async {
    final value = _properties[name];
    return interface == _itemInterface && value != null
        ? DBusGetPropertyResponse(value)
        : DBusMethodErrorResponse.unknownProperty();
  }

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async =>
      DBusGetAllPropertiesResponse(
          interface == _itemInterface ? _properties : {});
}

/// 单层菜单：根节点 id 为 0，第 n 项 id 为 n+1
class _TrayMenu extends DBusObject {
  final List<TrayEntry> Function() entries;

  _TrayMenu(this.entries) : super(_menuPath);

  static final Map<String, DBusValue> _properties = {
    'Version': const DBusUint32(3),
    'Status': const DBusString('normal'),
    'TextDirection': const DBusString('ltr'),
    'IconThemePath': DBusArray.string(const []),
  };

  Map<String, DBusValue> _itemProperties(int id) => id == 0
      ? {'children-display': const DBusString('submenu')}
      : {'label': DBusString(entries()[id - 1].label)};

  DBusStruct _node(int id, {bool children = false}) => DBusStruct([
        DBusInt32(id),
        DBusDict.stringVariant(_itemProperties(id)),
        DBusArray.variant([
          if (children)
            for (var i = 1; i <= entries().length; i++) _node(i)
        ]),
      ]);

  bool _exists(int id) => id >= 0 && id <= entries().length;

  void _event(int id, String type) {
    if (type == 'clicked' && id > 0 && _exists(id)) entries()[id - 1].onClick();
  }

  @override
  List<DBusIntrospectInterface> introspect() {
    DBusIntrospectMethod method(String name, String input, String output) =>
        DBusIntrospectMethod(name, args: [
          for (final s in input.split(' '))
            DBusIntrospectArgument(DBusSignature(s), DBusArgumentDirection.in_),
          for (final s in output.split(' ').where((s) => s.isNotEmpty))
            DBusIntrospectArgument(DBusSignature(s), DBusArgumentDirection.out),
        ]);
    return [
      DBusIntrospectInterface(_menuInterface, methods: [
        method('GetLayout', 'i i as', 'u (ia{sv}av)'),
        method('GetGroupProperties', 'ai as', 'a(ia{sv})'),
        method('GetProperty', 'i s', 'v'),
        method('Event', 'i s v u', ''),
        method('EventGroup', 'a(isvu)', 'ai'),
        method('AboutToShow', 'i', 'b'),
        method('AboutToShowGroup', 'ai', 'ai ai'),
      ], properties: [
        for (final p in _properties.entries)
          DBusIntrospectProperty(p.key, p.value.signature,
              access: DBusPropertyAccess.read)
      ])
    ];
  }

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != _menuInterface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    final v = call.values;
    switch ((call.name, call.signature.value)) {
      case ('GetLayout', 'iias'):
        final id = v[0].asInt32();
        if (!_exists(id)) return DBusMethodErrorResponse.invalidArgs();
        return DBusMethodSuccessResponse([
          const DBusUint32(1),
          _node(id, children: id == 0 && v[1].asInt32() != 0),
        ]);
      case ('GetGroupProperties', 'aias'):
        final ids = v[0].asInt32Array().toList();
        return DBusMethodSuccessResponse([
          DBusArray(DBusSignature('(ia{sv})'), [
            // 空列表表示全部
            for (final id in ids.isEmpty
                ? List.generate(entries().length + 1, (i) => i)
                : ids.where(_exists))
              DBusStruct(
                  [DBusInt32(id), DBusDict.stringVariant(_itemProperties(id))])
          ])
        ]);
      case ('GetProperty', 'is'):
        final id = v[0].asInt32();
        final value = _exists(id) ? _itemProperties(id)[v[1].asString()] : null;
        return value == null
            ? DBusMethodErrorResponse.invalidArgs()
            : DBusMethodSuccessResponse([DBusVariant(value)]);
      case ('Event', 'isvu'):
        _event(v[0].asInt32(), v[1].asString());
        return DBusMethodSuccessResponse();
      case ('EventGroup', 'a(isvu)'):
        for (final e in v[0].asArray()) {
          final s = e.asStruct();
          _event(s[0].asInt32(), s[1].asString());
        }
        return DBusMethodSuccessResponse([DBusArray.int32(const [])]);
      case ('AboutToShow', 'i'):
        // 总是重新读取：界面语言可能已切换
        return DBusMethodSuccessResponse([const DBusBoolean(true)]);
      case ('AboutToShowGroup', 'ai'):
        return DBusMethodSuccessResponse(
            [v[0], DBusArray.int32(const [])]);
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async {
    final value = _properties[name];
    return interface == _menuInterface && value != null
        ? DBusGetPropertyResponse(value)
        : DBusMethodErrorResponse.unknownProperty();
  }

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async =>
      DBusGetAllPropertiesResponse(
          interface == _menuInterface ? _properties : {});
}
