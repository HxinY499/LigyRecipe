/// 日期选择的底部浮层。
///
/// 用 forui 的日历，套在和菜谱页同一套白面浮层里。
library;

import 'package:flutter/material.dart';
import 'package:forui/forui.dart';

import '../../core/theme/app_theme.dart';

/// 日历左右留白：让日期网格不贴到浮层边缘。
///
/// 取代 forui 自带的 `padding: EdgeInsets.all(12)`——那个 padding 在
/// 「宽度由内容决定」的默认布局里够用，但这里日历要撑满容器，
/// 留白得由外层控制，否则算宽度时要跨层扣减，容易算错。
const _kCalendarInset = 8.0;

/// 撑满可用宽度的日历。
///
/// forui 日历的宽度是 `7 × daySize.width` 算出来的**固定值**（触屏预设 44，
/// 即 308px），内部网格 `crossAxisStride` 也直接取 `daySize.width`，
/// 没有任何弹性布局。所以想占满容器只能反过来做：
/// 用 [LayoutBuilder] 拿到可用宽度，除以 7 反算出格子宽度再喂回样式。
///
/// 同时去掉 forui 自带的描边卡片——日历已经躺在浮层的白面卡片里，
/// 再套一层 `ShapeDecoration(border + card 底色)` 就成了「框中框」。
class _StretchedCalendar extends StatelessWidget {
  const _StretchedCalendar({
    required this.control,
    required this.selectionControl,
  });

  final FGridCalendarControl control;
  final FDateSelectionControl selectionControl;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kCalendarInset),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 高度仍用主题预设的格子高度：只横向拉伸，竖向保持原比例，
          // 否则窄屏上格子会被拉成扁长方形。
          final base = context.theme.calendarStyle.dayPickerStyle.daySize;
          final width = constraints.maxWidth / DateTime.daysPerWeek;
          return FCalendar.grid(
            control: control,
            selectionControl: selectionControl,
            dayBuilder: _dayBuilder,
            style: FCalendarStyleDelta.delta(
              // 整体替换成透明无描边：融进浮层。
              decoration: const DecorationDelta.value(BoxDecoration()),
              // padding 归零，留白交给外层 Padding，
              // 这样 LayoutBuilder 拿到的宽度就是格子可用的全部宽度。
              padding: const EdgeInsetsGeometryDelta.value(EdgeInsets.zero),
              dayPickerStyle: FCalendarDayPickerStyleDelta.delta(
                daySize: Size(width, base.height),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 弹出日期选择浮层，返回选中的日期（仅年月日，本地时区）；取消返回 null。
Future<DateTime?> showAppDatePicker(
  BuildContext context, {
  required DateTime initial,
}) async {
  // forui 日历的 DateTime 一律是 UTC，进出都要转换。
  final start = DateTime.utc(2000);
  final end = DateTime.utc(2100, 12, 31);
  var selected = DateTime.utc(initial.year, initial.month, initial.day);

  // control 在 builder 外创建：浮层重建时实例不变，日历才不会重置到当月。
  final control = FGridCalendarControl(
    start: start,
    end: end,
    initial: selected,
  );
  final selectionControl = FDateSelectionControl.managedSingle(
    initial: selected,
    toggleable: false,
    onChange: (value) {
      if (value != null) selected = value;
    },
  );

  final result = await showFSheet<DateTime>(
    context: context,
    side: FLayout.btt,
    mainAxisMaxRatio: null,
    builder: (sheetContext) => _SheetShell(
      title: '选择日期',
      onConfirm: () => Navigator.pop(sheetContext, selected),
      child: _StretchedCalendar(
        control: control,
        selectionControl: selectionControl,
      ),
    ),
  );
  if (result == null) return null;
  return DateTime(result.year, result.month, result.day);
}

/// 日历格子：只画数字。
///
/// forui 默认用 `DateFormat.d(locale)`，中文 locale 下会渲染成「23日」，
/// 在 40px 宽的格子里挤成两行。日期网格的列头已经说明了语境，日号不需要单位。
Widget _dayBuilder(
  BuildContext context,
  FCalendarDayStyles styles,
  FLocalizations localizations,
  DateTime date,
  Set<FCalendarDayVariant> variants,
) {
  final style = styles.resolve(variants);
  return DecoratedBox(
    decoration: style.background,
    child: DecoratedBox(
      decoration: style.foreground,
      child: Center(child: Text('${date.day}', style: style.textStyle)),
    ),
  );
}

/// 选择器浮层外壳：白面 + 顶部大圆角 + 抓手 + 取消/确定。
class _SheetShell extends StatelessWidget {
  const _SheetShell({
    required this.title,
    required this.onConfirm,
    required this.child,
  });

  final String title;

  /// null 表示当前不可确认，按钮置灰不可点。
  final VoidCallback? onConfirm;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    // forui 的 sheet 不像 Material 的 bottom sheet 自带 Material 祖先，
    // 而壳内用了 InkWell，所以这里必须自己铺一层 Material。
    return Material(
      color: colors.surface,
      shape: context.radii.sheetTopShape,
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
              child: Row(
                children: [
                  _SheetAction(
                    label: '取消',
                    onTap: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _SheetAction(label: '确定', primary: true, onTap: onConfirm),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final String label;

  /// null 表示禁用：InkWell 不响应，文字降到 inactive。
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final enabled = onTap != null;
    final Color color;
    if (!enabled) {
      color = colors.inactive;
    } else {
      color = primary ? colors.primary : colors.muted;
    }
    return InkWell(
      onTap: onTap,
      borderRadius: context.radii.chipAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: color,
            fontWeight: primary ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
