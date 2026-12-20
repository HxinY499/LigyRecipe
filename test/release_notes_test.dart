import 'package:flutter_test/flutter_test.dart';
import 'package:ligy_recipe/core/update/release_notes.dart';

void main() {
  group('parseReleaseNotes', () {
    test('取出更新内容列表', () {
      const body = '''
## 更新内容

- 步骤可以单独计时，收起后面板仍继续
- 分类可以拖动排序
''';
      expect(parseReleaseNotes(body), ['步骤可以单独计时，收起后面板仍继续', '分类可以拖动排序']);
    });

    test('空 body 得到空列表', () {
      expect(parseReleaseNotes(null), isEmpty);
      expect(parseReleaseNotes(''), isEmpty);
      expect(parseReleaseNotes('   \n'), isEmpty);
    });

    test('只有标题没有条目时为空', () {
      expect(parseReleaseNotes('## 更新内容\n\n'), isEmpty);
    });

    test('标题后面出现下一个标题时截断', () {
      const body = '''
## 更新内容

- 第一条

## 安装

请自行下载 APK
''';
      expect(parseReleaseNotes(body), ['第一条']);
    });

    test('没有约定标题时仍尽量取出列表', () {
      const body = '''
- 步骤可以单独计时
- 分类可以拖动排序
''';
      expect(parseReleaseNotes(body), ['步骤可以单独计时', '分类可以拖动排序']);
    });

    test('去掉行内 markdown', () {
      const body = '''
## 更新内容

- 打开 **后台计时**
- 详见 [说明](https://example.com)
- 分类名用 `荤菜`
''';
      expect(parseReleaseNotes(body), ['打开 后台计时', '详见 说明', '分类名用 荤菜']);
    });

    test('没有列表时按非空行展示', () {
      expect(parseReleaseNotes('修了启动时偶发闪退'), ['修了启动时偶发闪退']);
    });

    test('行首的功能、修复、优化被收成类型', () {
      const body = '''
## 更新内容

- 功能 步骤可以单独计时
- 修复 计时通知不再重复响
- 优化 手帐分类改成可拖动排序
- 安装包暂时从对象存储下载
''';
      final items = parseReleaseNoteItems(body);
      expect(items.map((item) => item.kind).toList(), [
        ReleaseNoteKind.feature,
        ReleaseNoteKind.fix,
        ReleaseNoteKind.improvement,
        null,
      ]);
      expect(items.map((item) => item.text).toList(), [
        '步骤可以单独计时',
        '计时通知不再重复响',
        '手帐分类改成可拖动排序',
        '安装包暂时从对象存储下载',
      ]);
    });

    test('修复了启动闪退不算类型前缀', () {
      expect(
        parseReleaseNoteItems('## 更新内容\n\n- 修复了启动时偶发闪退').single.kind,
        isNull,
      );
      expect(parseReleaseNotes('## 更新内容\n\n- 修复了启动时偶发闪退'), ['修复了启动时偶发闪退']);
    });
  });
}
