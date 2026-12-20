import 'package:flutter/material.dart';
import 'package:forui/forui.dart';

import '../../../core/branding/app_brand.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'settings_widgets.dart';
import 'backup_screen.dart';
import 'categories_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bottom = MediaQuery.paddingOf(context).bottom + 24;
    return AppPageHeader(
      title: '设置',
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, bottom),
          sliver: SliverList.list(
            children: [
              const SectionLabel('我的手帐'),
              SettingsCard(
                children: [
                  SettingsItem(
                    icon: Icons.folder_outlined,
                    title: '分类管理',
                    subtitle: '新增、改名和排列分类',
                    showChevron: true,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const CategoriesScreen(),
                      ),
                    ),
                  ),
                  SettingsItem(
                    icon: Icons.save_alt_rounded,
                    title: '备份与恢复',
                    subtitle: '保存到本机文件，换机时导入',
                    showChevron: true,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const BackupScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const SectionLabel('关于'),
              SettingsCard(
                children: [
                  SettingsItem(
                    icon: FLucideIcons.bookOpen,
                    title: kAppDisplayName,
                    subtitle: '版本 $kAppVersion',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '菜谱、照片和教程链接只保存在这台设备上。',
                style: TextStyle(
                  fontSize: 13,
                  color: colors.muted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
