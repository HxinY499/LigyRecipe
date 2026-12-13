import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../core/media/image_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/local_image.dart';
import '../domain/recipe_models.dart';
import 'recipe_images.dart';
import 'recipe_widgets.dart';

class RecipeEditorScreen extends ConsumerStatefulWidget {
  const RecipeEditorScreen({super.key, this.recipeId, this.initial});

  final String? recipeId;
  final RecipeDraft? initial;

  @override
  ConsumerState<RecipeEditorScreen> createState() => _RecipeEditorScreenState();
}

class _RecipeEditorScreenState extends ConsumerState<RecipeEditorScreen> {
  late final String _ownerId =
      widget.recipeId ?? widget.initial?.id ?? const Uuid().v4();
  late RecipeDraft _draft = widget.initial ?? RecipeDraft(id: _ownerId);
  final _name = TextEditingController();
  final _servings = TextEditingController(text: '2');
  final _duration = TextEditingController(text: '0');
  final _ephemeral = <String>[];
  var _loading = false;
  var _saving = false;
  var _allowPop = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) _applyDraft(initial);
    if (widget.recipeId != null) {
      _loading = true;
      _load();
    }
  }

  Future<void> _load() async {
    final detail = await ref
        .read(recipeRepositoryProvider)
        .loadRecipe(widget.recipeId!);
    if (!mounted) return;
    if (detail == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _applyDraft(RecipeDraft.fromDetail(detail));
      _loading = false;
    });
  }

  void _applyDraft(RecipeDraft draft) {
    _draft = draft;
    _name.text = draft.name;
    _servings.text = '${draft.servings}';
    _duration.text = '${draft.durationMinutes}';
  }

  @override
  void dispose() {
    _name.dispose();
    _servings.dispose();
    _duration.dispose();
    super.dispose();
  }

  Future<void> _discardEphemeral() async {
    final storage = ref.read(imageStorageProvider);
    for (final path in _ephemeral) {
      await storage.deleteFile(path);
    }
    _ephemeral.clear();
  }

  Future<void> _requestPop() async {
    await _discardEphemeral();
    if (!mounted) return;
    setState(() => _allowPop = true);
    Navigator.of(context).pop();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showAppToast(context, message: '先写菜名', level: AppToastLevel.error);
      return;
    }
    setState(() => _saving = true);
    final draft = RecipeDraft(
      id: _ownerId,
      name: name,
      coverPath: _draft.coverPath,
      servings: int.tryParse(_servings.text.trim()) ?? 2,
      durationMinutes: int.tryParse(_duration.text.trim()) ?? 0,
      difficulty: _draft.difficulty,
      taste: _draft.taste,
      category: _draft.category,
      wantToCook: _draft.wantToCook,
      cookOften: _draft.cookOften,
      hasCooked: _draft.hasCooked,
      tagIds: List.of(_draft.tagIds),
      garnishes: List.of(_draft.garnishes),
      labels: List.of(_draft.labels),
      ingredients: _draft.ingredients,
      steps: _draft.steps,
      sources: widget.recipeId == null ? List.of(_draft.sources) : const [],
    );
    try {
      final id = await ref.read(recipeRepositoryProvider).saveRecipe(draft);
      _ephemeral.clear();
      if (!mounted) return;
      setState(() => _allowPop = true);
      Navigator.of(context).pop(id);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showAppToast(
          context,
          message: '保存失败：$error',
          level: AppToastLevel.error,
        );
      }
    }
  }

  Future<void> _pickCover() async {
    final path = await pickRecipeImage(
      context: context,
      storage: ref.read(imageStorageProvider),
      ownerId: _ownerId,
    );
    if (path == null || !mounted) return;
    final previous = _draft.coverPath;
    if (previous != null && _ephemeral.contains(previous)) {
      await ref.read(imageStorageProvider).deleteFile(previous);
      _ephemeral.remove(previous);
    }
    setState(() {
      _ephemeral.add(path);
      _draft.coverPath = path;
    });
  }

  void _clearCover() {
    final path = _draft.coverPath;
    if (path != null && _ephemeral.contains(path)) {
      ref.read(imageStorageProvider).deleteFile(path);
      _ephemeral.remove(path);
    }
    setState(() => _draft.coverPath = null);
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
        title: widget.recipeId == null ? '新菜' : '编辑菜品',
        actions: [
          AppHeaderAction(
            icon: FLucideIcons.check,
            tooltip: '保存',
            onTap: _saving ? null : _save,
          ),
        ],
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                children: [
                  AppTextField(controller: _name, label: const Text('菜名')),
                  const SizedBox(height: 12),
                  _CoverPicker(
                    path: _draft.coverPath,
                    storage: storage,
                    onPick: _pickCover,
                    onClear: _draft.coverPath == null ? null : _clearCover,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: _servings,
                          label: const Text('份数'),
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppTextField(
                          controller: _duration,
                          label: const Text('耗时（分钟）'),
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                        ),
                      ),
                    ],
                  ),
                  LabeledStars(
                    caption: '简易程度',
                    value: _draft.difficulty,
                    starCount: difficultyStarCount,
                    onChanged: (value) =>
                        setState(() => _draft.difficulty = value),
                  ),
                  LabeledStars(
                    caption: '美味程度',
                    value: _draft.taste,
                    starCount: tasteStarCount,
                    onChanged: (value) => setState(() => _draft.taste = value),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '分类',
                    style: TextStyle(color: colors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final category in RecipeCategory.values)
                        FilterChipButton(
                          label: category.label,
                          selected: _draft.category == category.value,
                          onTap: () =>
                              setState(() => _draft.category = category.value),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '标签',
                    style: TextStyle(color: colors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  _LabelPicker(
                    selected: _draft.labels,
                    onToggle: (name) => setState(() {
                      if (_draft.labels.contains(name)) {
                        _draft.labels.remove(name);
                      } else {
                        _draft.labels.add(name);
                      }
                    }),
                    onAdd: (name) => setState(() {
                      if (!_draft.labels.contains(name)) {
                        _draft.labels.add(name);
                      }
                    }),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionHeading('食材'),
                            for (var i = 0; i < _draft.ingredients.length; i++)
                              _IngredientRow(
                                key: ObjectKey(_draft.ingredients[i]),
                                item: _draft.ingredients[i],
                                onChanged: () => setState(() {}),
                                onRemove: () => setState(
                                  () => _draft.ingredients.removeAt(i),
                                ),
                                onUp: i == 0
                                    ? null
                                    : () => setState(() {
                                        final item = _draft.ingredients
                                            .removeAt(i);
                                        _draft.ingredients.insert(i - 1, item);
                                      }),
                                onDown: i == _draft.ingredients.length - 1
                                    ? null
                                    : () => setState(() {
                                        final item = _draft.ingredients
                                            .removeAt(i);
                                        _draft.ingredients.insert(i + 1, item);
                                      }),
                              ),
                            QuietAction(
                              label: '添加食材',
                              icon: FLucideIcons.plus,
                              onTap: () => setState(
                                () => _draft.ingredients.add(IngredientDraft()),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 108,
                        child: _GarnishColumn(
                          selected: _draft.garnishes,
                          onToggle: (name) => setState(() {
                            if (_draft.garnishes.contains(name)) {
                              _draft.garnishes.remove(name);
                            } else {
                              _draft.garnishes.add(name);
                            }
                          }),
                          onAdd: (name) => setState(() {
                            if (!_draft.garnishes.contains(name)) {
                              _draft.garnishes.add(name);
                            }
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SectionHeading('步骤'),
                  for (var i = 0; i < _draft.steps.length; i++)
                    _StepEditor(
                      key: ObjectKey(_draft.steps[i]),
                      index: i,
                      step: _draft.steps[i],
                      storage: storage,
                      onChanged: () => setState(() {}),
                      onPickImage: () => _pickStepImage(i),
                      onClearImage: () => _clearStepImage(i),
                      onRemove: () => _removeStep(i),
                      onUp: i == 0
                          ? null
                          : () => setState(() {
                              final step = _draft.steps.removeAt(i);
                              _draft.steps.insert(i - 1, step);
                            }),
                      onDown: i == _draft.steps.length - 1
                          ? null
                          : () => setState(() {
                              final step = _draft.steps.removeAt(i);
                              _draft.steps.insert(i + 1, step);
                            }),
                    ),
                  QuietAction(
                    label: '添加步骤',
                    icon: FLucideIcons.plus,
                    onTap: () => setState(() => _draft.steps.add(StepDraft())),
                  ),
                  if (_draft.sources.isNotEmpty && widget.recipeId == null) ...[
                    const SectionHeading('将保存的来源'),
                    for (final source in _draft.sources)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            PlatformBadge(platform: source.platform),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                source.title,
                                style: TextStyle(color: colors.ink),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  const SizedBox(height: 16),
                  AppButton(
                    onPress: _saving ? null : _save,
                    child: Text(_saving ? '保存中' : '保存'),
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _pickStepImage(int index) async {
    final path = await pickRecipeImage(
      context: context,
      storage: ref.read(imageStorageProvider),
      ownerId: _ownerId,
    );
    if (path == null || !mounted) return;
    final previous = _draft.steps[index].imagePath;
    if (previous != null && _ephemeral.contains(previous)) {
      await ref.read(imageStorageProvider).deleteFile(previous);
      _ephemeral.remove(previous);
    }
    setState(() {
      _ephemeral.add(path);
      _draft.steps[index].imagePath = path;
    });
  }

  void _clearStepImage(int index) {
    final path = _draft.steps[index].imagePath;
    if (path != null && _ephemeral.contains(path)) {
      ref.read(imageStorageProvider).deleteFile(path);
      _ephemeral.remove(path);
    }
    setState(() => _draft.steps[index].imagePath = null);
  }

  void _removeStep(int index) {
    final path = _draft.steps[index].imagePath;
    if (path != null && _ephemeral.contains(path)) {
      ref.read(imageStorageProvider).deleteFile(path);
      _ephemeral.remove(path);
    }
    setState(() => _draft.steps.removeAt(index));
  }
}

class _CoverPicker extends StatelessWidget {
  const _CoverPicker({
    required this.path,
    required this.storage,
    required this.onPick,
    required this.onClear,
  });

  final String? path;
  final ImageStorage storage;
  final VoidCallback onPick;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final current = path;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: onPick,
          child: ClipRRect(
            borderRadius: context.radii.cardAll,
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: current == null
                  ? DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.lerp(
                              colors.primarySoft,
                              colors.surface,
                              0.35,
                            )!,
                            Color.lerp(
                              colors.primary,
                              colors.canvasBase,
                              0.82,
                            )!,
                          ],
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '添加成品照片',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: colors.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '会显示在列表和详情顶部',
                            style: TextStyle(fontSize: 13, color: colors.muted),
                          ),
                        ],
                      ),
                    )
                  : LocalImage(storage: storage, relativePath: current),
            ),
          ),
        ),
        if (onClear != null)
          QuietAction(label: '移除照片', onTap: onClear, color: colors.muted),
      ],
    );
  }
}

class _LabelPicker extends StatelessWidget {
  const _LabelPicker({
    required this.selected,
    required this.onToggle,
    required this.onAdd,
  });

  final List<String> selected;
  final ValueChanged<String> onToggle;
  final ValueChanged<String> onAdd;

  @override
  Widget build(BuildContext context) {
    final extras = [
      for (final name in selected)
        if (!presetLabels.contains(name)) name,
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final name in [...presetLabels, ...extras])
          FilterChipButton(
            label: name,
            selected: selected.contains(name),
            onTap: () => onToggle(name),
          ),
        FilterChipButton(
          label: '加标签',
          selected: false,
          onTap: () => _add(context),
        ),
      ],
    );
  }

  Future<void> _add(BuildContext context) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: context.colors.surface,
        shape: context.radii.sheetShape,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '新标签',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: context.colors.ink,
                ),
              ),
              const SizedBox(height: 12),
              AppTextField(controller: controller, hint: '例如 腌制'),
              const SizedBox(height: 12),
              AppButton(
                onPress: () => Navigator.pop(context, controller.text.trim()),
                child: const Text('添加'),
              ),
            ],
          ),
        ),
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    onAdd(name);
  }
}

class _GarnishColumn extends StatelessWidget {
  const _GarnishColumn({
    required this.selected,
    required this.onToggle,
    required this.onAdd,
  });

  final List<String> selected;
  final ValueChanged<String> onToggle;
  final ValueChanged<String> onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final extras = [
      for (final name in selected)
        if (!commonGarnishes.contains(name)) name,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeading('小料'),
        for (final name in commonGarnishes) _option(context, name),
        for (final name in extras) _option(context, name),
        QuietAction(
          label: '其他',
          onTap: () => _addCustom(context),
          color: colors.muted,
        ),
      ],
    );
  }

  Widget _option(BuildContext context, String name) {
    final colors = context.colors;
    final chosen = selected.contains(name);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: chosen ? colors.primarySoft : colors.canvasBase,
        shape: RoundedRectangleBorder(
          borderRadius: context.radii.chipAll,
          side: BorderSide(color: chosen ? colors.primary : dishCardBorder),
        ),
        child: InkWell(
          onTap: () => onToggle(name),
          borderRadius: context.radii.chipAll,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Text(
              name,
              style: TextStyle(
                fontSize: 14,
                fontWeight: chosen ? FontWeight.w700 : FontWeight.w500,
                color: chosen ? colors.primary : colors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addCustom(BuildContext context) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: context.colors.surface,
        shape: context.radii.sheetShape,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '其他小料',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: context.colors.ink,
                ),
              ),
              const SizedBox(height: 12),
              AppTextField(controller: controller, hint: '例如姜末'),
              const SizedBox(height: 12),
              AppButton(
                onPress: () => Navigator.pop(context, controller.text.trim()),
                child: const Text('添加'),
              ),
            ],
          ),
        ),
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    onAdd(name);
  }
}

class _IngredientRow extends StatefulWidget {
  const _IngredientRow({
    super.key,
    required this.item,
    required this.onChanged,
    required this.onRemove,
    required this.onUp,
    required this.onDown,
  });

  final IngredientDraft item;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  @override
  State<_IngredientRow> createState() => _IngredientRowState();
}

class _IngredientRowState extends State<_IngredientRow> {
  late final _name = TextEditingController(text: widget.item.name);
  late final _amount = TextEditingController(text: widget.item.amount);

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: AppTextField(
              controller: _name,
              hint: '食材',
              onChange: (value) => widget.item.name = value,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: AppTextField(
              controller: _amount,
              hint: '用量',
              onChange: (value) => widget.item.amount = value,
            ),
          ),
          AppHeaderAction(
            icon: FLucideIcons.chevronUp,
            tooltip: '上移',
            onTap: widget.onUp,
          ),
          AppHeaderAction(
            icon: FLucideIcons.chevronDown,
            tooltip: '下移',
            onTap: widget.onDown,
          ),
          AppHeaderAction(
            icon: FLucideIcons.x,
            tooltip: '删除',
            onTap: widget.onRemove,
          ),
        ],
      ),
    );
  }
}

class _StepEditor extends StatefulWidget {
  const _StepEditor({
    super.key,
    required this.index,
    required this.step,
    required this.storage,
    required this.onChanged,
    required this.onPickImage,
    required this.onClearImage,
    required this.onRemove,
    required this.onUp,
    required this.onDown,
  });

  final int index;
  final StepDraft step;
  final ImageStorage storage;
  final VoidCallback onChanged;
  final VoidCallback onPickImage;
  final VoidCallback onClearImage;
  final VoidCallback onRemove;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  @override
  State<_StepEditor> createState() => _StepEditorState();
}

class _StepEditorState extends State<_StepEditor> {
  late final _instruction = TextEditingController(
    text: widget.step.instruction,
  );
  late final _timer = TextEditingController(
    text: widget.step.timerMinutes?.toString() ?? '',
  );

  @override
  void dispose() {
    _instruction.dispose();
    _timer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final image = widget.step.imagePath;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '第 ${widget.index + 1} 步',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 8),
          AppTextField(
            controller: _instruction,
            hint: '这一步做什么',
            multiline: true,
            minLines: 2,
            maxLines: 6,
            onChange: (value) => widget.step.instruction = value,
          ),
          const SizedBox(height: 8),
          AppTextField(
            controller: _timer,
            label: const Text('计时（可不填）'),
            hint: '分钟',
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChange: (value) {
              widget.step.timerMinutes = int.tryParse(value.trim());
            },
          ),
          if (image != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: context.radii.cardAll,
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: LocalImage(storage: widget.storage, relativePath: image),
              ),
            ),
          ],
          Wrap(
            spacing: 12,
            children: [
              QuietAction(
                label: image == null ? '步骤配图' : '更换配图',
                onTap: widget.onPickImage,
                color: colors.muted,
              ),
              if (image != null)
                QuietAction(
                  label: '去掉配图',
                  onTap: widget.onClearImage,
                  color: colors.muted,
                ),
              QuietAction(label: '上移', onTap: widget.onUp, color: colors.muted),
              QuietAction(
                label: '下移',
                onTap: widget.onDown,
                color: colors.muted,
              ),
              QuietAction(
                label: '删除步骤',
                onTap: widget.onRemove,
                color: colors.danger,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
