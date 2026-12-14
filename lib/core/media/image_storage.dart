import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class StoredImage {
  const StoredImage({
    required this.imagePath,
    required this.thumbnailPath,
    required this.width,
    required this.height,
    required this.sizeBytes,
  });

  final String imagePath;
  final String thumbnailPath;
  final int width;
  final int height;
  final int sizeBytes;
}

class ImageStorage {
  ImageStorage() : _overrideRoot = null;

  /// 把根目录指到一个给定路径（测试用）。
  ///
  /// 生产路径走 `getApplicationSupportDirectory()`，那是个 platform channel，
  /// 在纯 Dart 单测里拿不到。备份/分类配置的往返测试必须能真读真写文件，
  /// 用 mock 替掉整个 ImageStorage 反而测不到路径拼接这类最容易错的部分。
  ImageStorage.atRoot(String root) : _overrideRoot = root;

  final String? _overrideRoot;

  /// support 目录的绝对路径缓存。
  ///
  /// 库里存的都是相对 support 目录的路径，渲染时要拼回绝对路径。
  /// 拿这个目录要走一次 platform channel，而分类图标会出现在账单列表、
  /// 统计列表这类高频重建的地方——每次重建都异步查一遍会让图标闪一下。
  /// 所以进程内缓存一份，配合 [warmUp] 让渲染路径变成同步的。
  static String? _supportPath;

  /// 预热 support 目录缓存，使 [resolveSyncPath] 可用。应用启动时调用一次。
  static Future<void> warmUp() async {
    _supportPath ??= (await getApplicationSupportDirectory()).path;
  }

  /// 同步拼出绝对路径。未预热时返回 null，调用方需回退到异步的 [resolve]。
  static String? resolveSyncPath(String relativePath) {
    final root = _supportPath;
    return root == null ? null : p.join(root, relativePath);
  }

  Future<String> _supportRoot() async {
    final override = _overrideRoot;
    if (override != null) return override;
    return _supportPath ??= (await getApplicationSupportDirectory()).path;
  }

  /// 所有相对路径的根。备份恢复要在它下面建暂存目录、整体换 media 目录。
  Future<String> supportRoot() => _supportRoot();

  Future<Directory> _root() async {
    final root = Directory(p.join(await _supportRoot(), kMediaDirName));
    await root.create(recursive: true);
    return root;
  }

  /// 压成 JPEG。Linux 桌面没有压缩插件时改为复制原图。
  Future<File> _writeJpeg({
    required String sourcePath,
    required String targetPath,
    required int maxSide,
    required int quality,
  }) async {
    try {
      final compressed = await FlutterImageCompress.compressAndGetFile(
        sourcePath,
        targetPath,
        minWidth: maxSide,
        minHeight: maxSide,
        quality: quality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      if (compressed != null) return File(compressed.path);
      if (Platform.isAndroid || Platform.isIOS) {
        throw StateError('图片压缩失败');
      }
    } on MissingPluginException {
      // 桌面端没有这个插件。
    } on UnimplementedError {
      // Linux 上插件接口直接抛出。
    }
    final target = File(targetPath);
    await target.parent.create(recursive: true);
    if (p.normalize(sourcePath) == p.normalize(targetPath)) return target;
    if (await target.exists()) await target.delete();
    return File(sourcePath).copy(targetPath);
  }

  Future<StoredImage> store({
    required XFile source,
    required String transactionId,
    required String imageId,
  }) async {
    final root = await _root();
    final directory = Directory(p.join(root.path, transactionId));
    await directory.create(recursive: true);

    final imageFile = File(p.join(directory.path, '$imageId.jpg'));
    final thumbnailFile = File(p.join(directory.path, '${imageId}_thumb.jpg'));
    final compressed = await _writeJpeg(
      sourcePath: source.path,
      targetPath: imageFile.path,
      maxSide: 2048,
      quality: 85,
    );
    await _writeJpeg(
      sourcePath: compressed.path,
      targetPath: thumbnailFile.path,
      maxSide: 320,
      quality: 76,
    );

    final bytes = await imageFile.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final support = await _supportRoot();
    final result = StoredImage(
      imagePath: p.relative(imageFile.path, from: support),
      thumbnailPath: p.relative(thumbnailFile.path, from: support),
      width: frame.image.width,
      height: frame.image.height,
      sizeBytes: await imageFile.length(),
    );
    frame.image.dispose();
    codec.dispose();
    return result;
  }

  Future<File> resolve(String relativePath) async {
    return File(p.join(await _supportRoot(), relativePath));
  }

  Future<void> deleteFile(String relativePath) async {
    final file = await resolve(relativePath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> deleteTransactionDirectory(String transactionId) async {
    final root = await _root();
    final directory = Directory(p.join(root.path, transactionId));
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}

/// 壁纸的相对存储路径（相对 support 目录）。
///
/// 放在 `media/` 下面，这样它自动跟着备份的「整体换 media 目录」走，
/// 不需要在恢复流程里单独搬一次。
const kWallpaperRelativePath = '$kMediaDirName/wallpaper.jpg';

/// 图片根目录名（相对 support 目录）。
const kMediaDirName = 'media';
