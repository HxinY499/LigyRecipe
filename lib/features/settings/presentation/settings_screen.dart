import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'about_card.dart';
import 'backup_screen.dart';
import 'categories_screen.dart';
import 'settings_widgets.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final bottom = MediaQuery.paddingOf(context).bottom + 24;
    final showCookingMode = ref.watch(showCookingModeProvider);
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
                  SettingsItem(
                    icon: Icons.soup_kitchen_outlined,
                    title: '开始做菜',
                    subtitle: '在菜品详情页显示开始做菜按钮',
                    trailing: Switch(
                      value: showCookingMode,
                      onChanged: (value) => _setShowCookingMode(ref, value),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const SectionLabel('关于'),
              const AboutCard(),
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

  Future<void> _setShowCookingMode(WidgetRef ref, bool value) async {
    ref.read(showCookingModeProvider.notifier).state = value;
    try {
      await (await SharedPreferences.getInstance()).setBool(
        showCookingModePrefsKey,
        value,
      );
    } on Exception {
      // 开关已经生效，偏好写盘失败时下次启动回到默认关闭。
    }
  }
}
