import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/util/AppLock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAuth extends LocalAuthPlatform {
  bool supported = true;
  bool accept = false;
  int asked = 0;

  @override
  Future<bool> isDeviceSupported() async => supported;
  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async {
    asked++;
    // 指纹不可用时须能改用锁屏密码，否则会被永久锁在外面
    expect(options.biometricOnly, isFalse);
    return accept;
  }
}

void main() {
  late FakeAuth auth;

  setUp(() => auth = LocalAuthPlatform.instance = FakeAuth());
  tearDown(() => AppLock.enabled = false);

  Future<void> start(WidgetTester t, {required bool enabled}) async {
    SharedPreferences.setMockInitialValues({'appLock': enabled});
    await AppLock.load();
    await t.pumpWidget(
        const MaterialApp(home: AppLock(child: Text('contenido'))));
    await t.pumpAndSettle();
  }

  final lock = find.text(l10n.unlock);

  testWidgets('启动即锁定；取消后保持锁定，验证通过才放行', (t) async {
    await start(t, enabled: true);
    expect(auth.asked, 1);
    expect(lock, findsOneWidget);
    auth.accept = true;
    await t.tap(lock);
    await t.pumpAndSettle();
    expect(lock, findsNothing);
  });

  testWidgets('短暂离开不锁定，关闭时从不锁定', (t) async {
    auth.accept = true;
    await start(t, enabled: true);
    void go(AppLifecycleState s) =>
        t.binding.handleAppLifecycleStateChanged(s);
    go(AppLifecycleState.paused);
    go(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(auth.asked, 1);
    expect(lock, findsNothing);

    await t.pumpWidget(const SizedBox());
    await start(t, enabled: false);
    expect(lock, findsNothing);
    expect(auth.asked, 1);
  });

  testWidgets('设备已取消锁屏时不会永久锁死', (t) async {
    auth.supported = false;
    await start(t, enabled: true);
    expect(lock, findsNothing);
  });

  testWidgets('更改开关须先验证', (t) async {
    await start(t, enabled: false);
    expect(await AppLock.setEnabled(true), isFalse);
    expect(AppLock.enabled, isFalse);
    auth.accept = true;
    expect(await AppLock.setEnabled(true), isTrue);
    await AppLock.load();
    expect(AppLock.enabled, isTrue);
  });
}
