import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';

import '../platform/source_launcher.dart';

class BackupFiles {
  static const _channel = MethodChannel(platformChannelName);
  static const _type = XTypeGroup(label: '里格菜谱备份', extensions: ['ligy']);

  static Future<bool> save(File file, String name) async {
    if (Platform.isAndroid) {
      return await _channel.invokeMethod<bool>('exportBackup', {
            'path': file.path,
            'name': name,
          }) ??
          false;
    }
    final destination = await FileSelectorPlatform.instance.getSaveLocation(
      acceptedTypeGroups: const [_type],
      options: SaveDialogOptions(suggestedName: name),
    );
    if (destination == null) return false;
    await file.copy(destination.path);
    return true;
  }

  static Future<bool> load(File file) async {
    if (Platform.isAndroid) {
      return await _channel.invokeMethod<bool>('importBackup', {
            'path': file.path,
          }) ??
          false;
    }
    final source = await FileSelectorPlatform.instance.openFile(
      acceptedTypeGroups: const [_type],
    );
    if (source == null) return false;
    await File(source.path).copy(file.path);
    return true;
  }
}
