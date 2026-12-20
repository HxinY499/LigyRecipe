import 'package:flutter_test/flutter_test.dart';
import 'package:ligy_recipe/core/update/update_service.dart';

void main() {
  const sha256 =
      'fb262b6dea1d448ae7f81b7751175de350a5af717399c40d6d49ba09f5adc845';
  const apkUrl =
      'https://ligy-tally-releases.oss-cn-hangzhou.aliyuncs.com/recipe/LigyRecipe-1.2.0.apk';

  String manifest({
    String tag = 'v1.2.0',
    String url = apkUrl,
    String name = 'LigyRecipe-1.2.0.apk',
    Object? sha = sha256,
    int size = 24600000,
    String body = '## 更新内容\n\n- 步骤可以单独计时',
  }) {
    final shaField = sha == null ? '' : '"sha256": "$sha",';
    final encodedBody = body.contains('\n')
        ? '"${body.replaceAll('\n', r'\n')}"'
        : '"$body"';
    return '''
{
  "tag_name": "$tag",
  "body": $encodedBody,
  "apk_name": "$name",
  "apk_url": "$url",
  "apk_size": $size,
  $shaField
  "unused": true
}
''';
  }

  test('清单地址指向菜谱目录下的 latest.json', () {
    expect(
      kUpdateManifestUrl,
      'https://ligy-tally-releases.oss-cn-hangzhou.aliyuncs.com/recipe/latest.json',
    );
    expect(kUpdateCacheDirName, 'updates');
  });

  test('合法清单解析出版本、地址、校验值和更新文案', () {
    final info = parseUpdateManifest(manifest());
    expect(info, isNotNull);
    expect(info!.version.toString(), '1.2.0');
    expect(info.tagName, 'v1.2.0');
    expect(info.apkName, 'LigyRecipe-1.2.0.apk');
    expect(info.apkUrl, apkUrl);
    expect(info.apkSize, 24600000);
    expect(info.sha256, sha256);
    expect(info.releaseNotes, contains('步骤可以单独计时'));
  });

  test('校验值允许大写，解析后收成小写', () {
    final info = parseUpdateManifest(manifest(sha: sha256.toUpperCase()));
    expect(info?.sha256, sha256);
  });

  test('没有 sha256 仍然能解析', () {
    final info = parseUpdateManifest(manifest(sha: null));
    expect(info, isNotNull);
    expect(info!.sha256, isNull);
  });

  test('没写安装包文件名时用菜谱默认名', () {
    final source = manifest().replaceAll(
      '"apk_name": "LigyRecipe-1.2.0.apk",',
      '',
    );
    final info = parseUpdateManifest(source);
    expect(info?.apkName, 'LigyRecipe-1.2.0.apk');
  });

  test('格式不对时返回 null', () {
    expect(parseUpdateManifest('{'), isNull);
    expect(parseUpdateManifest('[]'), isNull);
    expect(parseUpdateManifest(manifest(tag: 'not-a-version')), isNull);
    expect(
      parseUpdateManifest(manifest(url: 'http://insecure.example/a.apk')),
      isNull,
    );
    expect(parseUpdateManifest(manifest(name: 'LigyRecipe-1.2.0.zip')), isNull);
    expect(parseUpdateManifest(manifest(sha: 'too-short')), isNull);
  });
}
