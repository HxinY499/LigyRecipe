import 'package:flutter_test/flutter_test.dart';
import 'package:ligy_recipe/core/source/source_display.dart';

void main() {
  test('keeps a real tutorial title', () {
    expect(
      sourceDisplayTitle(
        platform: 'bilibili',
        title: ' 红烧肉教程 ',
        pageUrl: 'https://www.bilibili.com/video/BV1xx411c7mD',
        shareUrl: 'https://b23.tv/demo',
      ),
      '红烧肉教程',
    );
  });

  test('falls back when the title is empty or itself a url', () {
    expect(
      sourceDisplayTitle(
        platform: 'xiaohongshu',
        title: '   ',
        pageUrl: 'https://www.xiaohongshu.com/explore/64ab12cd34ef5678901234ab',
        shareUrl: 'http://xhslink.com/a/demo',
      ),
      '小红书图文笔记',
    );
    expect(
      sourceDisplayTitle(
        platform: 'bilibili',
        title: 'https://www.bilibili.com/video/BV1xx411c7mD',
        pageUrl: 'https://www.bilibili.com/video/BV1xx411c7mD',
        shareUrl: 'https://b23.tv/demo',
      ),
      'B 站视频教程',
    );
    expect(
      sourceDisplayTitle(
        platform: 'other',
        title: 'HTTP://Example.COM/recipe',
        pageUrl: 'https://www.example.com/recipe',
        shareUrl: 'https://www.example.com/recipe',
      ),
      'example.com',
    );
    expect(
      sourceDisplayTitle(
        platform: 'other',
        title: '',
        pageUrl: '',
        shareUrl: 'not-a-url',
      ),
      '外部教程链接',
    );
  });

  test('copies the page url when it is present', () {
    expect(
      sourceCopyLink(
        pageUrl: 'https://www.bilibili.com/video/BV1xx411c7mD',
        shareUrl: 'https://b23.tv/demo',
      ),
      'https://www.bilibili.com/video/BV1xx411c7mD',
    );
    expect(
      sourceCopyLink(pageUrl: '  ', shareUrl: 'https://b23.tv/demo'),
      'https://b23.tv/demo',
    );
  });
}
