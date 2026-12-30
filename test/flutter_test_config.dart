import 'dart:async';

import 'package:cloudpavilion/l10n/l10n.dart';

// 测试环境系统语言为 [en_US, zh_CN]，此前实际以中文运行（布局断言按中文宽度）；
// 新增英语后需显式固定
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  LocaleController.selected = 'zh';
  await testMain();
}
