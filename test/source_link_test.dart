import 'package:flutter_test/flutter_test.dart';
import 'package:ligy_recipe/core/source/source_link.dart';

void main() {
  test('extracts a url from shared text and trims trailing punctuation', () {
    final url = extractShareUrl('番茄炒蛋 https://b23.tv/AbCd12，复制打开');
    expect(url, 'https://b23.tv/AbCd12');
  });

  test('follows a short link and keeps both addresses', () async {
    final transport = _ScriptedTransport([
      (uri) {
        expect(uri.host, 'b23.tv');
        return const LinkHttpResponse(
          statusCode: 302,
          headers: {'location': 'https://www.bilibili.com/video/BV1xx411c7mD'},
          body: '',
        );
      },
      (uri) {
        expect(uri.path, '/video/BV1xx411c7mD');
        return const LinkHttpResponse(
          statusCode: 200,
          headers: {},
          body:
              '<html><head><meta property="og:title" content="番茄炒蛋教程"></head></html>',
        );
      },
    ]);
    final resolved = await SourceLinkResolver(
      transport: transport,
    ).resolve('https://b23.tv/AbCd12');

    expect(resolved.platform, SourcePlatform.bilibili);
    expect(resolved.shareUrl, 'https://b23.tv/AbCd12');
    expect(resolved.pageUrl, 'https://www.bilibili.com/video/BV1xx411c7mD');
    expect(resolved.appUrl, 'bilibili://video/BV1xx411c7mD');
    expect(resolved.title, '番茄炒蛋教程');
    expect(resolved.resolved, isTrue);
  });

  test('builds a xiaohongshu app url from the resolved note page', () async {
    const note = '64ab12cd34ef5678901234ab';
    final transport = _ScriptedTransport([
      (uri) => const LinkHttpResponse(
        statusCode: 302,
        headers: {'location': 'https://www.xiaohongshu.com/explore/$note'},
        body: '',
      ),
      (uri) => const LinkHttpResponse(
        statusCode: 200,
        headers: {},
        body: '<title>红烧肉</title>',
      ),
    ]);
    final resolved = await SourceLinkResolver(
      transport: transport,
    ).resolve('http://xhslink.com/a/share1');

    expect(resolved.platform, SourcePlatform.xiaohongshu);
    expect(resolved.shareUrl, 'http://xhslink.com/a/share1');
    expect(resolved.pageUrl, 'https://www.xiaohongshu.com/explore/$note');
    expect(resolved.appUrl, 'xhsdiscover://item/$note');
    expect(resolved.title, '红烧肉');
  });

  test('keeps the original address when resolution fails', () async {
    final transport = _ScriptedTransport([(uri) => throw Exception('offline')]);
    final resolved = await SourceLinkResolver(
      transport: transport,
    ).resolve('https://b23.tv/offline');

    expect(resolved.shareUrl, 'https://b23.tv/offline');
    expect(resolved.pageUrl, 'https://b23.tv/offline');
    expect(resolved.resolved, isFalse);
    expect(resolved.platform, SourcePlatform.bilibili);
  });
}

class _ScriptedTransport implements LinkTransport {
  _ScriptedTransport(this._steps);

  final List<LinkHttpResponse Function(Uri uri)> _steps;
  var _index = 0;

  @override
  Future<LinkHttpResponse> send(Uri uri) async => _steps[_index++](uri);

  @override
  void close() {}
}
