import 'package:flutter/material.dart';
import 'package:forui/forui.dart';

import '../../../core/branding/app_brand.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'appearance_screen.dart';
import 'settings_widgets.dart';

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
              SettingsCard(
                children: [
                  SettingsItem(
                    icon: FLucideIcons.palette,
                    title: '外观',
                    subtitle: '深浅、主题色、圆角和壁纸',
                    showChevron: true,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AppearanceScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 18),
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
