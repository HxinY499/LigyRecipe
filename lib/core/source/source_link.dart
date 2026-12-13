import 'dart:convert';

import 'package:http/http.dart' as http;

/// 教程来源的平台标识。界面用它区分 B 站、小红书和其他链接。
enum SourcePlatform {
  bilibili('bilibili', 'B站'),
  xiaohongshu('xiaohongshu', '小红书'),
  other('other', '其他');

  const SourcePlatform(this.key, this.label);

  final String key;
  final String label;

  static SourcePlatform fromKey(String key) =>
      SourcePlatform.values.where((item) => item.key == key).firstOrNull ??
      SourcePlatform.other;
}

class ResolvedSourceLink {
  const ResolvedSourceLink({
    required this.platform,
    required this.shareUrl,
    required this.pageUrl,
    required this.appUrl,
    required this.title,
    required this.resolved,
  });

  final SourcePlatform platform;

  /// 用户分享或粘贴进来的原始地址。
  final String shareUrl;

  /// 短链跳转之后的页面地址。解析失败时与 [shareUrl] 相同。
  final String pageUrl;

  /// 对应 App 的页面地址。无法从页面地址抽出内容 id 时为空。
  final String? appUrl;

  final String? title;

  /// 是否已经离开短链，或确认当前地址就是页面地址。
  final bool resolved;
}

class LinkHttpResponse {
  const LinkHttpResponse({
    required this.statusCode,
    required this.headers,
    required this.body,
  });

  final int statusCode;
  final Map<String, String> headers;
  final String body;
}

abstract class LinkTransport {
  Future<LinkHttpResponse> send(Uri uri);
  void close() {}
}

const linkUserAgent =
    'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

class HttpLinkTransport implements LinkTransport {
  HttpLinkTransport(this._client);

  final http.Client _client;

  @override
  Future<LinkHttpResponse> send(Uri uri) async {
    final request = http.Request('GET', uri)
      ..followRedirects = false
      ..headers['user-agent'] = linkUserAgent
      ..headers['accept'] = 'text/html,application/xhtml+xml';
    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 12));
    final bytes = <int>[];
    await for (final chunk in streamed.stream) {
      bytes.addAll(chunk);
      if (bytes.length >= 200000) break;
    }
    return LinkHttpResponse(
      statusCode: streamed.statusCode,
      headers: streamed.headers,
      body: utf8.decode(bytes, allowMalformed: true),
    );
  }

  @override
  void close() => _client.close();
}

class SourceLinkResolver {
  SourceLinkResolver({this._transport});

  final LinkTransport? _transport;

  Future<ResolvedSourceLink> resolve(String raw) async {
    final injected = _transport;
    if (injected != null) return _resolve(raw, injected);
    final client = http.Client();
    final transport = HttpLinkTransport(client);
    try {
      return await _resolve(raw, transport);
    } finally {
      transport.close();
    }
  }

  Future<ResolvedSourceLink> _resolve(
    String raw,
    LinkTransport transport,
  ) async {
    final shareUrl = extractShareUrl(raw);
    if (shareUrl == null) {
      throw const FormatException('没有找到链接');
    }
    final initial = Uri.parse(shareUrl);
    var current = initial;
    String? title;
    var fetched = false;
    try {
      for (var hop = 0; hop < 6; hop++) {
        final response = await transport.send(current);
        fetched = true;
        if (response.statusCode >= 300 && response.statusCode < 400) {
          final location = _header(response.headers, 'location');
          if (location == null || location.isEmpty) break;
          current = current.resolve(location);
          continue;
        }
        title = extractHtmlTitle(response.body);
        final canonical = extractCanonicalUrl(response.body);
        if (canonical != null) {
          final resolved = current.resolve(canonical);
          if (resolved != current && _isHttp(resolved)) current = resolved;
        }
        break;
      }
    } catch (_) {
      title = null;
      if (!fetched) current = initial;
    }
    final platform = _platformOf(initial, current);
    return ResolvedSourceLink(
      platform: platform,
      shareUrl: shareUrl,
      pageUrl: current.toString(),
      appUrl: buildAppUrl(platform, current),
      title: title,
      resolved: fetched,
    );
  }
}

String? extractShareUrl(String raw) {
  final match = RegExp(
    r'''https?://[A-Za-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]+''',
    caseSensitive: false,
  ).firstMatch(raw);
  if (match == null) return null;
  var url = match.group(0)!;
  while (url.isNotEmpty && '.,;!)]\'"'.contains(url[url.length - 1])) {
    url = url.substring(0, url.length - 1);
  }
  final uri = Uri.tryParse(url);
  if (uri == null || !_isHttp(uri) || uri.host.isEmpty) return null;
  return url;
}

SourcePlatform detectPlatform(Uri uri) {
  final host = uri.host.toLowerCase();
  if (host == 'b23.tv' ||
      host.endsWith('.b23.tv') ||
      host == 'bilibili.com' ||
      host.endsWith('.bilibili.com')) {
    return SourcePlatform.bilibili;
  }
  if (host == 'xhslink.com' ||
      host.endsWith('.xhslink.com') ||
      host == 'xiaohongshu.com' ||
      host.endsWith('.xiaohongshu.com') ||
      host == 'xhs.cn' ||
      host.endsWith('.xhs.cn')) {
    return SourcePlatform.xiaohongshu;
  }
  return SourcePlatform.other;
}

String? buildAppUrl(SourcePlatform platform, Uri page) {
  final text = page.toString();
  switch (platform) {
    case SourcePlatform.bilibili:
      final bv = RegExp(r'BV[0-9A-Za-z]{10}').firstMatch(text);
      if (bv != null) return 'bilibili://video/${bv.group(0)}';
      final av = RegExp(r'/video/av(\d+)').firstMatch(page.path);
      if (av != null) return 'bilibili://video/${av.group(1)}';
      final ep = RegExp(r'/bangumi/play/(ep\d+|ss\d+)').firstMatch(page.path);
      if (ep != null) return 'bilibili://bangumi/season/${ep.group(1)}';
      return null;
    case SourcePlatform.xiaohongshu:
      final id = _xiaohongshuNoteId(page);
      if (id == null) return null;
      return 'xhsdiscover://item/$id';
    case SourcePlatform.other:
      return null;
  }
}

String? extractHtmlTitle(String html) {
  final og = _metaContent(html, 'og:title') ?? _metaContent(html, 'title');
  if (og != null && og.trim().isNotEmpty) return _cleanTitle(og);
  final title = RegExp(
    r'<title[^>]*>([^<]+)</title>',
    caseSensitive: false,
  ).firstMatch(html);
  if (title == null) return null;
  final text = _cleanTitle(_decodeHtml(title.group(1)!));
  return text.isEmpty ? null : text;
}

String? extractCanonicalUrl(String html) {
  final og = _metaContent(html, 'og:url');
  if (og != null && og.startsWith('http')) return og;
  final link = RegExp(
    '<link[^>]+rel=["\']canonical["\'][^>]*>',
    caseSensitive: false,
  ).firstMatch(html);
  if (link == null) return null;
  final href = RegExp(
    'href=["\']([^"\']+)["\']',
    caseSensitive: false,
  ).firstMatch(link.group(0)!);
  final value = href?.group(1);
  if (value == null || !value.startsWith('http')) return null;
  return _decodeHtml(value);
}

String? _xiaohongshuNoteId(Uri page) {
  final patterns = [
    RegExp(r'/explore/([0-9a-zA-Z]{16,32})'),
    RegExp(r'/discovery/item/([0-9a-zA-Z]{16,32})'),
    RegExp(r'[?&](?:noteId|item_id)=([0-9a-zA-Z]{16,32})'),
  ];
  final text = page.toString();
  for (final pattern in patterns) {
    final match = pattern.firstMatch(text);
    if (match != null) return match.group(1);
  }
  return null;
}

SourcePlatform _platformOf(Uri original, Uri resolved) {
  final fromOriginal = detectPlatform(original);
  if (fromOriginal != SourcePlatform.other) return fromOriginal;
  return detectPlatform(resolved);
}

bool _isHttp(Uri uri) => uri.scheme == 'http' || uri.scheme == 'https';

String? _header(Map<String, String> headers, String name) {
  for (final entry in headers.entries) {
    if (entry.key.toLowerCase() == name) return entry.value;
  }
  return null;
}

String? _metaContent(String html, String key) {
  final tag = RegExp(
    '<meta\\s+[^>]*(?:property|name)\\s*=\\s*["\']${RegExp.escape(key)}["\'][^>]*>',
    caseSensitive: false,
  ).firstMatch(html);
  if (tag == null) return null;
  final content = RegExp(
    'content\\s*=\\s*["\']([^"\']+)["\']',
    caseSensitive: false,
  ).firstMatch(tag.group(0)!);
  if (content == null) return null;
  return _decodeHtml(content.group(1)!);
}

String _cleanTitle(String value) {
  return value.replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _decodeHtml(String value) {
  return value
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&nbsp;', ' ');
}
