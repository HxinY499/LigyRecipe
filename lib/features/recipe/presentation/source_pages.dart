import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

import '../../../app/providers.dart';
import '../../../core/source/source_link.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../domain/recipe_models.dart';
import 'recipe_editor_screen.dart';
import 'recipe_widgets.dart';

class SourceEditorPage extends ConsumerStatefulWidget {
  const SourceEditorPage({super.key, this.recipeId});

  /// 为空时只把解析结果交回编辑页，保存菜品时再写入。
  final String? recipeId;

  @override
  ConsumerState<SourceEditorPage> createState() => _SourceEditorPageState();
}

class _SourceEditorPageState extends ConsumerState<SourceEditorPage> {
  final _url = TextEditingController();
  final _title = TextEditingController();
  ResolvedSourceLink? _link;
  var _busy = false;

  @override
  void dispose() {
    _url.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _resolve() async {
    setState(() => _busy = true);
    try {
      final link = await ref
          .read(sourceLinkResolverProvider)
          .resolve(_url.text);
      if (!mounted) return;
      setState(() {
        _link = link;
        _busy = false;
        if ((link.title ?? '').isNotEmpty && _title.text.trim().isEmpty) {
          _title.text = link.title!;
        }
      });
    } on FormatException {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, message: '没有找到链接', level: AppToastLevel.error);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, message: '解析失败：$error', level: AppToastLevel.error);
    }
  }

  Future<void> _save() async {
    final link = _link;
    if (link == null) {
      showAppToast(context, message: '先解析链接', level: AppToastLevel.error);
      return;
    }
    final title = _title.text.trim();
    if (title.isEmpty) {
      showAppToast(context, message: '写上来源标题', level: AppToastLevel.error);
      return;
    }
    final source = SourceDraft(
      platform: link.platform.key,
      title: title,
      shareUrl: link.shareUrl,
      pageUrl: link.pageUrl,
    );
    final recipeId = widget.recipeId;
    if (recipeId == null) {
      Navigator.of(context).pop(source);
      return;
    }
    await ref
        .read(recipeRepositoryProvider)
        .addSource(recipeId: recipeId, source: source);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AppTopBar(
      title: '添加来源',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AppTextField(
            controller: _url,
            label: const Text('分享链接'),
            hint: '粘贴 B 站或小红书链接',
          ),
          const SizedBox(height: 12),
          AppButton(
            onPress: _busy ? null : _resolve,
            variant: AppButtonVariant.secondary,
            child: Text(_busy ? '解析中' : '解析链接'),
          ),
          if (_link != null) ...[
            const SizedBox(height: 16),
            _ResolvedPreview(link: _link!),
            const SizedBox(height: 12),
            AppTextField(controller: _title, label: const Text('标题')),
            const SizedBox(height: 16),
            AppButton(onPress: _save, child: const Text('保存到来源')),
          ],
        ],
      ),
    );
  }
}

class ShareSavePage extends ConsumerStatefulWidget {
  const ShareSavePage({super.key, required this.link});

  final ResolvedSourceLink link;

  @override
  ConsumerState<ShareSavePage> createState() => _ShareSavePageState();
}

class _ShareSavePageState extends ConsumerState<ShareSavePage> {
  late final _title = TextEditingController(text: widget.link.title ?? '');
  final _search = TextEditingController();
  var _query = '';

  @override
  void dispose() {
    _title.dispose();
    _search.dispose();
    super.dispose();
  }

  SourceDraft _draft() {
    return SourceDraft(
      platform: widget.link.platform.key,
      title: _title.text.trim(),
      shareUrl: widget.link.shareUrl,
      pageUrl: widget.link.pageUrl,
    );
  }

  Future<void> _saveTo(String recipeId) async {
    if (_title.text.trim().isEmpty) {
      showAppToast(context, message: '写上来源标题', level: AppToastLevel.error);
      return;
    }
    await ref
        .read(recipeRepositoryProvider)
        .addSource(recipeId: recipeId, source: _draft());
    if (!mounted) return;
    showAppToast(context, message: '已保存来源', level: AppToastLevel.success);
    Navigator.of(context).pop();
  }

  void _createRecipe() {
    if (_title.text.trim().isEmpty) {
      showAppToast(context, message: '写上来源标题', level: AppToastLevel.error);
      return;
    }
    final source = _draft();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeEditorScreen(
          initial: RecipeDraft(name: source.title, sources: [source]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summaries = ref.watch(recipeSummariesProvider);
    final colors = context.colors;
    return AppTopBar(
      title: '保存分享',
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          _ResolvedPreview(link: widget.link),
          const SizedBox(height: 12),
          AppTextField(controller: _title, label: const Text('标题')),
          const SizedBox(height: 16),
          AppButton(
            onPress: _createRecipe,
            prefix: const Icon(FLucideIcons.plus),
            child: const Text('新建菜品并保存'),
          ),
          const SizedBox(height: 16),
          Text('或保存到已有菜品', style: TextStyle(color: colors.muted)),
          const SizedBox(height: 8),
          AppTextField(
            controller: _search,
            hint: '搜索菜名',
            onChange: (value) => setState(() => _query = value.trim()),
          ),
          const SizedBox(height: 8),
          ...summaries.maybeWhen(
            data: (rows) {
              final visible = rows.where((row) {
                if (_query.isEmpty) return true;
                return row.name.toLowerCase().contains(_query.toLowerCase());
              });
              if (visible.isEmpty) {
                return [
                  Text('没有可保存的菜品', style: TextStyle(color: colors.muted)),
                ];
              }
              return [
                for (final row in visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppButton(
                      onPress: () => _saveTo(row.id),
                      variant: AppButtonVariant.secondary,
                      child: Text(row.name),
                    ),
                  ),
              ];
            },
            orElse: () => const [Center(child: CircularProgressIndicator())],
          ),
        ],
      ),
    );
  }
}

class _ResolvedPreview extends StatelessWidget {
  const _ResolvedPreview({required this.link});

  final ResolvedSourceLink link;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.canvasBase,
      shape: context.radii.cardShape(side: BorderSide(color: colors.line)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PlatformBadge(platform: link.platform.key),
            const SizedBox(height: 8),
            Text(
              link.resolved ? '已解析页面地址' : '没能解析短链接，将保留原始地址',
              style: TextStyle(fontSize: 13, color: colors.muted),
            ),
            const SizedBox(height: 6),
            Text(
              '原始 ${link.shareUrl}',
              style: TextStyle(fontSize: 12, color: colors.ink),
            ),
            const SizedBox(height: 4),
            Text(
              '页面 ${link.pageUrl}',
              style: TextStyle(fontSize: 12, color: colors.ink),
            ),
          ],
        ),
      ),
    );
  }
}
