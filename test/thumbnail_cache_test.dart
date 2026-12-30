import 'package:cloudpavilion/api/FileApi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> key(String user, [String entity = 'e1']) async {
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://s', 'currentUserName': user});
    return FileApi.thumbnailKey('cloudreve://my/a.jpg', entity);
  }

  test('缩略图缓存键区分账号与文件版本', () async {
    final a = await key('a');
    expect(await key('b'), isNot(a));
    expect(await key('a', 'e2'), isNot(a));
    expect(await key('a'), a);
  });

  test('同一账号、版本的缩略图地址不重复请求，换账号不复用', () async {
    final a = await key('a');
    FileApi.writeUrlCacheForTest(a, 'http://s/a.jpg',
        DateTime.now().millisecondsSinceEpoch + 60000);
    expect(
        await FileApi.getThumbnailUrl('cloudreve://my/a.jpg', entity: 'e1'),
        'http://s/a.jpg');
    await key('b');
    expect(FileApi.readUrlCacheForTest(await key('b')), isNull);
  });
}
