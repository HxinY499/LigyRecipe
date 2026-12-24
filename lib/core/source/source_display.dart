import 'source_link.dart';

/// 详情页教程来源的展示标题。空标题或本身是链接时，不把 URL 露出来。
String sourceDisplayTitle({
  required String platform,
  required String title,
  required String pageUrl,
  required String shareUrl,
}) {
  final trimmed = title.trim();
  if (trimmed.isNotEmpty && !_isBareUrl(trimmed)) return trimmed;
  switch (SourcePlatform.fromKey(platform)) {
    case SourcePlatform.xiaohongshu:
      return '小红书图文笔记';
    case SourcePlatform.bilibili:
      return 'B 站视频教程';
    case SourcePlatform.other:
      return _hostLabel(pageUrl) ?? _hostLabel(shareUrl) ?? '外部教程链接';
  }
}

/// 复制链接时优先用解析后的页面地址。
String sourceCopyLink({required String pageUrl, required String shareUrl}) {
  final page = pageUrl.trim();
  if (page.isNotEmpty) return page;
  return shareUrl.trim();
}

bool _isBareUrl(String value) {
  final lower = value.toLowerCase();
  return lower.startsWith('http://') || lower.startsWith('https://');
}

String? _hostLabel(String url) {
  final host = Uri.tryParse(url.trim())?.host;
  if (host == null || host.isEmpty) return null;
  return host.startsWith('www.') ? host.substring(4) : host;
}
