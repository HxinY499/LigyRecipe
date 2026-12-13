import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ledger_date.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/local_image.dart';
import '../application/recipe_repository.dart';
import '../domain/recipe_models.dart';
import 'recipe_images.dart';
import 'recipe_widgets.dart';

class CookLogEditorScreen extends ConsumerStatefulWidget {
  const CookLogEditorScreen({super.key, required this.recipeId});

  final String recipeId;

  @override
  ConsumerState<CookLogEditorScreen> createState() =>
      _CookLogEditorScreenState();
}

class _CookLogEditorScreenState extends ConsumerState<CookLogEditorScreen> {
  late final String _ownerId = const Uuid().v4();
  final _changes = TextEditingController();
  final _photos = <String>[];
  DateTime _day = DateTime.now();
  var _tastiness = 4;
  var _saving = false;
  var _allowPop = false;

  @override
  void dispose() {
    _changes.dispose();
    super.dispose();
  }

  Future<void> _discard() async {
    final storage = ref.read(imageStorageProvider);
    for (final path in _photos) {
      await storage.deleteFile(path);
    }
    _photos.clear();
  }

  Future<void> _requestPop() async {
    await _discard();
    if (!mounted) return;
    setState(() => _allowPop = true);
    Navigator.of(context).pop();
  }

  Future<void> _pickDay() async {
    final picked = await showAppDatePicker(context, initial: _day);
    if (picked == null || !mounted) return;
    setState(() => _day = picked);
  }

  Future<void> _addPhoto() async {
    if (_photos.length >= maxCookLogPhotos) {
      showAppToast(context, message: '最多 $maxCookLogPhotos 张照片');
      return;
    }
    final path = await pickRecipeImage(
      context: context,
      storage: ref.read(imageStorageProvider),
      ownerId: _ownerId,
    );
    if (path == null || !mounted) return;
    setState(() => _photos.add(path));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(recipeRepositoryProvider)
          .addCookLog(
            logId: _ownerId,
            recipeId: widget.recipeId,
            cookedOn: _day,
            tastiness: _tastiness,
            changes: _changes.text,
            photoPaths: List.of(_photos),
          );
      _photos.clear();
      if (!mounted) return;
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(context, message: '保存失败：$error', level: AppToastLevel.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final storage = ref.watch(imageStorageProvider);
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _requestPop();
      },
      child: AppTopBar(
        title: '做菜记录',
        actions: [
          AppHeaderAction(
            icon: FLucideIcons.check,
            tooltip: '保存',
            onTap: _saving ? null : _save,
          ),
        ],
        body: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          children: [
            Text('日期', style: TextStyle(color: colors.muted, fontSize: 13)),
            const SizedBox(height: 8),
            AppButton(
              onPress: _pickDay,
              variant: AppButtonVariant.secondary,
              child: Text('${formatDay(_day)} ${formatWeekday(_day)}'),
            ),
            const SizedBox(height: 16),
            Text('好吃程度', style: TextStyle(color: colors.muted, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in tastinessLabels.entries)
                  FilterChipButton(
                    label: entry.value,
                    selected: _tastiness == entry.key,
                    onTap: () => setState(() => _tastiness = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _changes,
              label: const Text('这次改了什么'),
              hint: '例如少盐、多炖了十分钟',
              multiline: true,
              minLines: 3,
              maxLines: 6,
            ),
            const SizedBox(height: 16),
            Text('照片', style: TextStyle(color: colors.muted, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final path in _photos)
                  ClipRRect(
                    borderRadius: context.radii.chipAll,
                    child: SizedBox.square(
                      dimension: 84,
                      child: LocalImage(storage: storage, relativePath: path),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            AppButton(
              onPress: _addPhoto,
              variant: AppButtonVariant.secondary,
              prefix: const Icon(FLucideIcons.image),
              child: const Text('添加照片'),
            ),
            const SizedBox(height: 16),
            AppButton(
              onPress: _saving ? null : _save,
              child: Text(_saving ? '保存中' : '保存记录'),
            ),
          ],
        ),
      ),
    );
  }
}
