import 'package:cloudpavilion/api/FileApi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const uri = 'cloudreve://my';

  setUp(() =>
      SharedPreferences.setMockInitialValues({'currentUserName': 'a'}));

  test('列表快照：同账号同排序可读，换账号或清缓存后不可读', () async {
    await FileApi.saveSnapshot(uri, '|', {'files': []});
    expect(await FileApi.readSnapshot(uri, '|'), {'files': []});
    expect(await FileApi.readSnapshot(uri, 'name|asc'), isNull);
    expect(await FileApi.readSnapshot('$uri/x', '|'), isNull);

    final sp = await SharedPreferences.getInstance();
    await sp.setString('currentUserName', 'b');
    expect(await FileApi.readSnapshot(uri, '|'), isNull);

    await sp.setString('currentUserName', 'a');
    FileApi.clearAllCache();
    await pumpEventQueue();
    expect(await FileApi.readSnapshot(uri, '|'), isNull);
  });

  test('列表快照：超出上限淘汰最久未用的目录', () async {
    for (var i = 0; i < FileApi.snapshotLimit; i++) {
      await FileApi.saveSnapshot('$uri/$i', '|', {});
    }
    await FileApi.saveSnapshot('$uri/0', '|', {}); // 重新使用第一个
    await FileApi.saveSnapshot('$uri/new', '|', {});
    expect(await FileApi.readSnapshot('$uri/0', '|'), isNotNull);
    expect(await FileApi.readSnapshot('$uri/1', '|'), isNull);
    expect(await FileApi.readSnapshot('$uri/new', '|'), isNotNull);
  });
}
