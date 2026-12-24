import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/platform/source_launcher.dart';
import '../../../core/source/source_display.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ledger_date.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/journal.dart';
import '../../../shared/widgets/local_image.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../domain/recipe_models.dart';
import 'cook_log_editor_screen.dart';
import 'cooking_screen.dart';
import 'recipe_editor_screen.dart';
import 'recipe_widgets.dart';
import 'step_timer_dialog.dart';

class RecipeDetailScreen extends ConsumerWidget {
  const RecipeDetailScreen({super.key, required this.recipeId});

  final String recipeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(recipeDetailProvider(recipeId));
    return detail.when(
      loading: () => const AppTopBar(
        title: '菜品',
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => AppTopBar(
        title: '菜品',
        body: EmptyHint(title: '没有打开这道菜', subtitle: '$error'),
      ),
      data: (value) {
        if (value == null) {
          return const AppTopBar(
            title: '菜品',
            body: EmptyHint(title: '这道菜已经删除', subtitle: '返回列表看看其他的。'),
          );
        }
        return _DetailBody(detail: value);
      },
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.detail});

  final RecipeDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recipe = detail.recipe;
    final colors = context.colors;
    final storage = ref.watch(imageStorageProvider);
    final bottom = MediaQuery.paddingOf(context).bottom + 24;
    final categories = ref.watch(categoriesProvider).valueOrNull;
    final repo = ref.watch(recipeRepositoryProvider);
    final showCookingMode = ref.watch(showCookingModeProvider);
    return AppTopBar(
      title: '菜品',
      actions: [
        AppHeaderAction(
          icon: recipe.favorite ? Icons.favorite : Icons.favorite_outline,
          tooltip: recipe.favorite ? '取消收藏' : '收藏',
          color: colors.brightness == Brightness.dark
              ? const Color(0xFFFF6B6B)
              : const Color(0xFFE53935),
          onTap: () => repo.setStatus(recipe.id, favorite: !recipe.favorite),
        ),
        AppHeaderAction(
          icon: recipe.pinned ? Icons.push_pin : Icons.push_pin_outlined,
          tooltip: recipe.pinned ? '取消置顶' : '置顶',
          onTap: () => repo.setStatus(recipe.id, pinned: !recipe.pinned),
        ),
        AppHeaderAction(
          icon: FLucideIcons.squarePen,
          tooltip: '编辑',
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => RecipeEditorScreen(recipeId: recipe.id),
              ),
            );
          },
        ),
        AppHeaderAction(
          icon: FLucideIcons.trash2,
          tooltip: '删除',
          onTap: () => _delete(context, ref),
        ),
      ],
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, bottom),
          sliver: SliverList.list(
            children: [
              if (recipe.coverPath != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(3, 12, 3, 20),
                  child: JournalPhoto(
                    large: true,
                    child: AspectRatio(
                      aspectRatio: 1.65,
                      child: GestureDetector(
                        onTap: () =>
                            _openPhoto(context, ref, recipe.coverPath!),
                        child: LocalImage(
                          storage: storage,
                          relativePath: recipe.coverPath!,
                        ),
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      recipe.name,
                      style: TextStyle(
                        fontFamily: journalFont,
                        fontSize: 32,
                        height: 1.25,
                        color: colors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: colors.primary,
                      backgroundColor: colors.primarySoft,
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            CookLogEditorScreen(recipeId: recipe.id),
                      ),
                    ),
                    icon: const Icon(FLucideIcons.notebookPen, size: 17),
                    label: const Text('记一次'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                [
                  categories
                          ?.where((item) => item.id == recipe.category)
                          .firstOrNull
                          ?.name ??
                      RecipeCategory.fromValue(recipe.category).label,
                  ...detail.labels,
                ].join(' · '),
                style: TextStyle(color: colors.primary, fontSize: 14),
              ),
              const SizedBox(height: 6),
              RecipeMeta(
                cookCount: detail.logs.length,
                durationMinutes: recipe.durationMinutes,
                fontSize: 14,
              ),
              LabeledStars(
                caption: '简易程度',
                value: recipe.difficulty,
                starCount: difficultyStarCount,
              ),
              LabeledStars(
                caption: '美味程度',
                value: recipe.taste,
                starCount: tasteStarCount,
              ),
              const SizedBox(height: 14),
              if (showCookingMode &&
                  (detail.steps.isNotEmpty ||
                      detail.ingredients.isNotEmpty ||
                      detail.garnishes.isNotEmpty))
                AppButton(
                  onPress: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CookingScreen(detail: detail),
                    ),
                  ),
                  prefix: const Icon(Icons.soup_kitchen_outlined),
                  child: const Text('开始做菜'),
                ),
              const TimerStrip(),
              _JournalSection(
                title: '食材',
                child: detail.ingredients.isEmpty
                    ? Text('还没有食材', style: TextStyle(color: colors.muted))
                    : Column(
                        children: [
                          for (var i = 0; i < detail.ingredients.length; i++)
                            Padding(
                              padding: EdgeInsets.only(
                                bottom: i == detail.ingredients.length - 1
                                    ? 0
                                    : 8,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      detail.ingredients[i].name,
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: colors.ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      detail.ingredients[i].amount.isEmpty
                                          ? '用量未填'
                                          : detail.ingredients[i].amount,
                                      textAlign: TextAlign.end,
                                      style: TextStyle(
                                        fontSize: 15,
                                        color: colors.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
              if (detail.garnishes.isNotEmpty)
                _JournalSection(
                  title: '小料',
                  child: Text(
                    detail.garnishes.join('、'),
                    style: TextStyle(color: colors.ink, fontSize: 16),
                  ),
                ),
              _JournalSection(
                title: '步骤',
                child: detail.steps.isEmpty
                    ? Text('还没有步骤', style: TextStyle(color: colors.muted))
                    : Column(
                        children: [
                          for (var i = 0; i < detail.steps.length; i++)
                            _StepTile(
                              index: i,
                              step: detail.steps[i],
                              recipeName: recipe.name,
                            ),
                        ],
                      ),
              ),
              if (detail.sources.isNotEmpty)
                _JournalSection(
                  title: '教程来源',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < detail.sources.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            thickness: 0.6,
                            color: colors.lineSoft,
                            indent: 32,
                          ),
                        _SourceTile(source: detail.sources[i]),
                      ],
                    ],
                  ),
                ),
              _JournalSection(
                title: '做菜记录',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (detail.logs.isEmpty)
                      Text('还没有做过', style: TextStyle(color: colors.muted)),
                    for (var i = 0; i < detail.logs.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 20,
                          thickness: 0.6,
                          color: colors.lineSoft,
                        ),
                      _LogTile(view: detail.logs[i]),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showAppConfirmDialog(
      context,
      message: '删除「${detail.recipe.name}」？菜品、步骤和做菜记录会一起去掉。',
      confirmLabel: '删除',
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(recipeRepositoryProvider).deleteRecipe(detail.recipe.id);
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _JournalSection extends StatelessWidget {
  const _JournalSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const JournalDivider(),
          const SizedBox(height: 16),
          JournalHeading(title),
          const SizedBox(height: 13),
          child,
        ],
      ),
    );
  }
}

class _StepTile extends ConsumerWidget {
  const _StepTile({
    required this.index,
    required this.step,
    required this.recipeName,
  });
  final String recipeName;

  final int index;
  final StepRow step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final storage = ref.watch(imageStorageProvider);
    final timer = step.timerMinutes;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Text(
              '${index + 1}',
              style: TextStyle(
                fontFamily: journalFont,
                fontSize: 18,
                color: colors.primary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.instruction,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.5,
                    color: colors.ink,
                  ),
                ),
                if (step.imagePath != null) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => _openPhoto(context, ref, step.imagePath!),
                    child: ClipRRect(
                      borderRadius: context.radii.chipAll,
                      child: SizedBox(
                        height: 140,
                        width: double.infinity,
                        child: LocalImage(
                          storage: storage,
                          relativePath: step.imagePath!,
                        ),
                      ),
                    ),
                  ),
                ],
                if (timer != null && timer > 0)
                  QuietAction(
                    label: '计时 $timer 分钟',
                    icon: FLucideIcons.timer,
                    color: colors.muted,
                    onTap: () => showStepTimer(
                      context,
                      minutes: timer,
                      title: '$recipeName · 第 ${index + 1} 步',
                      stepId: step.id,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceTile extends ConsumerWidget {
  const _SourceTile({required this.source});

  final RecipeSourceRow source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final displayTitle = sourceDisplayTitle(
      platform: source.platform,
      title: source.title,
      pageUrl: source.pageUrl,
      shareUrl: source.shareUrl,
    );
    return InkWell(
      onTap: () => _open(context, ref),
      onLongPress: () => _showActions(context, ref),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PlatformIcon(platform: source.platform),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                displayTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  height: 22 / 14.5,
                  color: colors.ink,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 22,
              child: Center(
                child: Icon(
                  FLucideIcons.arrowUpRight,
                  size: 15,
                  color: colors.inactive,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showActions(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.colors.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(FLucideIcons.externalLink),
              title: const Text('在原 App 中打开'),
              onTap: () {
                Navigator.pop(ctx);
                _open(context, ref);
              },
            ),
            ListTile(
              leading: const Icon(FLucideIcons.copy),
              title: const Text('复制链接'),
              onTap: () async {
                Navigator.pop(ctx);
                await Clipboard.setData(
                  ClipboardData(
                    text: sourceCopyLink(
                      pageUrl: source.pageUrl,
                      shareUrl: source.shareUrl,
                    ),
                  ),
                );
                if (!context.mounted) return;
                showAppToast(
                  context,
                  message: '已复制链接',
                  level: AppToastLevel.success,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final outcome = await ref
        .read(sourceLauncherProvider)
        .launch(
          SourceOpenRequest.fromRow(
            platform: source.platform,
            shareUrl: source.shareUrl,
            pageUrl: source.pageUrl,
          ),
        );
    if (!context.mounted || outcome != SourceOpenOutcome.failed) return;
    showAppToast(context, message: '无法打开链接', level: AppToastLevel.error);
  }
}

class _LogTile extends ConsumerWidget {
  const _LogTile({required this.view});

  final CookLogView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final storage = ref.watch(imageStorageProvider);
    final day = dateFromDayKey(view.log.cookedOn);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${formatDay(day)} ${formatWeekday(day)}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
              ),
            ),
            Text(
              tastinessLabel(view.log.tastiness),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.ink,
              ),
            ),
            AppHeaderAction(
              icon: FLucideIcons.trash2,
              tooltip: '删除记录',
              onTap: () async {
                final confirmed = await showAppConfirmDialog(
                  context,
                  message: '删除这条做菜记录？',
                  confirmLabel: '删除',
                );
                if (!confirmed) return;
                await ref
                    .read(recipeRepositoryProvider)
                    .deleteCookLog(view.log.id);
              },
            ),
          ],
        ),
        if (view.log.changes.isNotEmpty)
          Text(
            view.log.changes,
            style: TextStyle(fontSize: 14, color: colors.ink, height: 1.4),
          ),
        if (view.photos.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 72,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: view.photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final path = view.photos[index].imagePath;
                return GestureDetector(
                  onTap: () => _openPhotos(context, ref, index),
                  child: ClipRRect(
                    borderRadius: context.radii.chipAll,
                    child: SizedBox.square(
                      dimension: 72,
                      child: LocalImage(storage: storage, relativePath: path),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _openPhotos(
    BuildContext context,
    WidgetRef ref,
    int index,
  ) async {
    final storage = ref.read(imageStorageProvider);
    final images = <ImageProvider>[];
    for (final photo in view.photos) {
      final file = await storage.resolve(photo.imagePath);
      if (await file.exists()) images.add(FileImage(file));
    }
    if (images.isEmpty || !context.mounted) return;
    await showPhotoViewer(
      context,
      images: images,
      initialIndex: index.clamp(0, images.length - 1),
    );
  }
}

Future<void> _openPhoto(
  BuildContext context,
  WidgetRef ref,
  String relativePath,
) async {
  final file = await ref.read(imageStorageProvider).resolve(relativePath);
  if (!await file.exists() || !context.mounted) return;
  await showPhotoViewer(context, images: [FileImage(file)]);
}
