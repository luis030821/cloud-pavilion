import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/page/index/FileSelectionMixin.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Page extends StatefulWidget {
  const _Page(this.item);
  final FileItemModel item;
  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> with FileSelectionMixin<_Page> {
  int opened = 0;
  @override
  List<FileItemModel> get visibleItems => [widget.item];
  @override
  void openItem(FileItemModel obj) => opened++;
  @override
  void afterAction() {}
  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  testWidgets('double click opens without selecting; single click selects',
      (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    final item = FileItemModel.fromJson(
        {'name': 'a', 'path': 'cloudreve://my/a', 'type': 1});
    await t.pumpWidget(MaterialApp(home: _Page(item)));
    final s = t.state<_PageState>(find.byType(_Page));

    s.tapItem(item);
    expect(s.selected, isEmpty);
    s.tapItem(item);
    await t.pump(const Duration(seconds: 1));
    expect(s.opened, 1);
    expect(s.selected, isEmpty);

    s.tapItem(item);
    await t.pump(const Duration(seconds: 1));
    expect(s.selected, {item});
    debugDefaultTargetPlatformOverride = null;
  });
}
