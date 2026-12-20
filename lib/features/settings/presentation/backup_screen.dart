import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/providers.dart';
import '../../../core/backup/backup_files.dart';
import '../../../core/backup/recipe_backup.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/chef_cat.dart';
import '../../../shared/widgets/journal.dart';
import '../../recipe/domain/recipe_models.dart';
import 'settings_widgets.dart';

enum _Task { save, restore, undo }

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});
  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  String? _progress;
  String? _last;
  ({String title, String stats})? _success;
  bool _hasPrevious = false;
  final _date = DateFormat('yyyy年M月d日 HH:mm');

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<File> _previous() async => File(
    p.join(
      await ref.read(imageStorageProvider).supportRoot(),
      'before-restore.ligy',
    ),
  );

  Future<void> _refresh() async {
    final exists = await (await _previous()).exists();
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _hasPrevious = exists;
        _last = prefs.getString('lastBackup');
      });
    }
  }

  String _stats(BackupSummary info) =>
      '${info.recipes} 道菜 · ${info.logs} 条记录 · ${info.images} 张照片';

  Future<void> _run(_Task task) async {
    if (_progress != null) return;
    setState(() {
      _success = null;
      _progress = task == _Task.save ? '正在整理菜谱与照片…' : '正在读取备份…';
    });
    Directory? tmp;
    try {
      final storage = ref.read(imageStorageProvider);
      final backup = RecipeBackup(ref.read(databaseProvider), storage);
      final previous = await _previous();
      tmp = await Directory(await storage.supportRoot()).createTemp('backup_');
      final file = File(p.join(tmp.path, 'recipes.ligy'));
      if (task == _Task.save) {
        final info = await backup.exportTo(file);
        final name =
            '里格菜谱-${DateFormat('yyyyMMdd-HHmmss').format(info.date)}.ligy';
        if (!mounted || !await BackupFiles.save(file, name)) return;
        _success = (title: '备份成功', stats: _stats(info));
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('lastBackup', _date.format(info.date));
      } else {
        if (task == _Task.undo) {
          await previous.copy(file.path);
        } else if (!await BackupFiles.load(file)) {
          return;
        }
        if (!mounted) return;
        setState(() => _progress = '正在校验文件…');
        final info = await backup.inspect(file);
        if (!mounted) return;
        final confirmed = await showAppConfirmDialog(
          context,
          message:
              '恢复 ${_date.format(info.date)} 的备份？\n${_stats(info)}\n\n当前菜谱与记录将被替换。恢复前会保留一份本机副本。',
          confirmLabel: '确认替换',
        );
        if (!confirmed || !mounted) return;
        setState(() => _progress = '正在保存当前副本并恢复菜谱…');
        final safety = File(p.join(tmp.path, 'original.ligy'));
        await backup.exportTo(safety);
        // 若导入失败，保留原先的撤销副本。
        final older = File(p.join(tmp.path, 'previous.ligy'));
        if (await previous.exists()) await previous.rename(older.path);
        try {
          await safety.rename(previous.path);
          await backup.restore(file);
        } catch (_) {
          if (await older.exists()) await older.rename(previous.path);
          rethrow;
        }
        if (!mounted) return;
        ref.read(recipeFilterProvider.notifier).state = const RecipeFilter();
        _success = (title: '已恢复菜谱', stats: _stats(info));
      }
      if (mounted) await _refresh();
    } catch (e) {
      if (mounted) {
        final message = switch (e) {
          FormatException() => e.message,
          PlatformException() => e.message ?? '无法打开文件',
          FileSystemException() => '请检查剩余空间和文件读写权限。',
          _ => '操作未完成，请检查备份文件后重试。',
        };
        showAppToast(context, message: message, level: AppToastLevel.error);
      }
    } finally {
      if (mounted) setState(() => _progress = null);
      try {
        await tmp?.delete(recursive: true);
      } on FileSystemException {
        /* 临时文件下次可清理 */
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return PopScope(
      canPop: _progress == null,
      child: AppTopBar(
        title: '备份与恢复',
        body: AbsorbPointer(
          absorbing: _progress != null,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
            children: [
              const Center(child: ChefCat(size: 106, pose: JellyPose.book)),
              const SizedBox(height: 8),
              Center(
                child: JournalHeading(_success?.title ?? '把手帐带去新手机', size: 23),
              ),
              const SizedBox(height: 10),
              Text(
                _success?.stats ?? '菜谱、分类、收藏、置顶、教程链接、下厨记录与照片都会打包到同一个文件。',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.muted, height: 1.6),
              ),
              const SizedBox(height: 24),
              if (_progress != null) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 14),
                Text(_progress!, textAlign: TextAlign.center),
              ] else ...[
                AppButton(
                  onPress: () => _run(_Task.save),
                  prefix: const Icon(Icons.file_download_outlined),
                  child: const Text('导出本地备份'),
                ),
                const SizedBox(height: 8),
                Text(
                  _last == null ? '还没有导出过备份' : '上次导出  $_last',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: colors.muted),
                ),
                const SizedBox(height: 28),
                SettingsCard(
                  children: [
                    SettingsItem(
                      icon: Icons.restore,
                      title: '从文件恢复',
                      subtitle: '选择 .ligy 文件，确认后替换',
                      showChevron: true,
                      onTap: () => _run(_Task.restore),
                    ),
                    if (_hasPrevious)
                      SettingsItem(
                        icon: Icons.undo,
                        title: '恢复上一次本机副本',
                        subtitle: '只保留最近一次恢复前的数据',
                        onTap: () => _run(_Task.undo),
                        showChevron: true,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  '备份文件未加密，请妥善保管。换机前把文件复制到新设备，再选择「从文件恢复」。',
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.muted,
                    height: 1.6,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
