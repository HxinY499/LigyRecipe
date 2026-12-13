import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

import '../core/appearance/appearance.dart';
import '../core/platform/incoming_share.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_theme.dart';
import '../features/recipe/presentation/cook_log_list_screen.dart';
import '../features/recipe/presentation/recipe_editor_screen.dart';
import '../features/recipe/presentation/recipe_list_screen.dart';
import '../features/recipe/presentation/recipe_widgets.dart';
import '../features/recipe/presentation/source_pages.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../shared/widgets/app_widgets.dart';
import 'providers.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  final PageController _controller = PageController();
  final IncomingShare _share = IncomingShare();
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _share.start(_onShare);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onShare(String raw) async {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final link = await ref.read(sourceLinkResolverProvider).resolve(raw);
      if (!mounted) return;
      Navigator.of(context).pop();
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ShareSavePage(link: link)),
      );
    } on FormatException {
      if (!mounted) return;
      Navigator.of(context).pop();
      showAppToast(context, message: '没有找到链接', level: AppToastLevel.error);
    } catch (error) {
      if (!mounted) return;
      Navigator.of(context).pop();
      showAppToast(
        context,
        message: '无法读取分享：$error',
        level: AppToastLevel.error,
      );
    }
  }

  void _jumpTo(int value) {
    if (value == _index) return;
    HapticFeedback.selectionClick();
    setState(() => _index = value);
    _controller.jumpToPage(value);
  }

  Future<void> _createRecipe() {
    return Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const RecipeEditorScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final floating = ref.watch(navBarStyleProvider) == NavBarStyle.floating;
    final pages = PageView(
      controller: _controller,
      onPageChanged: (value) => setState(() => _index = value),
      physics: const ClampingScrollPhysics(),
      children: const [
        RecipeListScreen(),
        CookLogListScreen(),
        SettingsScreen(),
      ],
    );
    return Scaffold(
      extendBody: floating,
      body: floating
          ? Builder(
              builder: (context) {
                final media = MediaQuery.of(context);
                return MediaQuery(
                  data: media.copyWith(
                    padding: media.padding.copyWith(
                      bottom:
                          media.padding.bottom + _BottomNavBar.floatingOverlap,
                    ),
                  ),
                  child: pages,
                );
              },
            )
          : pages,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _index == 0
          ? _NewRecipeButton(onPressed: _createRecipe)
          : null,
      bottomNavigationBar: _BottomNavBar(
        index: _index,
        onChange: _jumpTo,
        floating: floating,
      ),
    );
  }
}

class _NewRecipeButton extends StatelessWidget {
  const _NewRecipeButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.action,
      shape: const StadiumBorder(),
      elevation: 2,
      shadowColor: Theme.of(context).shadowColor.withValues(alpha: 0.22),
      child: InkWell(
        onTap: onPressed,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(FLucideIcons.plus, size: 20, color: colors.onAction),
              const SizedBox(width: 6),
              Text(
                '新菜',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: colors.onAction,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavBar extends StatelessWidget {
  const _BottomNavBar({
    required this.index,
    required this.onChange,
    required this.floating,
  });

  final int index;
  final ValueChanged<int> onChange;
  final bool floating;

  static const _items = [
    (icon: FLucideIcons.bookOpen, label: '菜谱'),
    (icon: FLucideIcons.history, label: '记录'),
    (icon: FLucideIcons.settings2, label: '设置'),
  ];

  static const _barHeight = 58.0;
  static const _floatHeight = 54.0;
  static const _floatSideInset = 16.0;
  static const _floatBottomInset = 10.0;
  static const floatingOverlap = _floatHeight + _floatBottomInset;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final row = Row(
      children: [
        for (var i = 0; i < _items.length; i++)
          Expanded(
            child: _NavItem(
              icon: _items[i].icon,
              label: _items[i].label,
              selected: index == i,
              onTap: () => onChange(i),
            ),
          ),
      ],
    );
    if (floating) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          _floatSideInset,
          0,
          _floatSideInset,
          _floatBottomInset + bottomInset,
        ),
        child: Container(
          height: _floatHeight,
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(_floatHeight / 2),
            border: Border.all(color: colors.line),
            boxShadow: colors.shadowCard,
          ),
          clipBehavior: Clip.antiAlias,
          child: row,
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.92),
        border: Border(top: BorderSide(color: colors.line)),
      ),
      child: SizedBox(
        height: _barHeight + bottomInset,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: row,
        ),
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem>
    with SingleTickerProviderStateMixin {
  static const _dip = 0.88;
  static const _pulseDuration = Duration(milliseconds: 280);

  late final AnimationController _pulse = AnimationController(
    duration: _pulseDuration,
    vsync: this,
  );
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: _dip,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 30,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: _dip,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 70,
    ),
  ]).animate(_pulse);

  @override
  void didUpdateWidget(_NavItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) {
      _pulse.duration = context.motion(_pulseDuration);
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: TweenAnimationBuilder<Color?>(
        duration: context.motion(const Duration(milliseconds: 220)),
        curve: Curves.easeOutCubic,
        tween: ColorTween(end: widget.selected ? logoRose : logoRoseSoft),
        builder: (context, color, _) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: context.motion(const Duration(milliseconds: 220)),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: widget.selected
                    ? const Color(0xFFFDE8EF)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _scale,
                    builder: (context, child) =>
                        Transform.scale(scale: _scale.value, child: child),
                    child: Icon(widget.icon, size: 20, color: color),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.label,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      height: 1.1,
                      fontWeight: widget.selected
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
