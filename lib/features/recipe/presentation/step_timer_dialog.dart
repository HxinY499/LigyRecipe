import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/chef_cat.dart';
import '../../../shared/widgets/journal.dart';
import '../application/kitchen_timers.dart';

Future<void> showStepTimer(
  BuildContext context, {
  required int minutes,
  required String title,
  required String stepId,
}) => _showTimers(context, stepId: stepId, title: title, minutes: minutes);

Future<void> _showTimers(
  BuildContext context, {
  String? stepId,
  String? title,
  int? minutes,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  backgroundColor: context.colors.surface,
  builder: (context) => SafeArea(
    child: Consumer(
      builder: (context, ref, _) {
        final timers = ref.watch(kitchenTimersProvider);
        final draft = stepId != null && timers.lookup(stepId) == null;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: JournalHeading('下厨计时', size: 24)),
              const SizedBox(height: 10),
              if (draft) ...[
                Text(title!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                _TimerDuration(
                  initial: minutes!,
                  start: (duration) => timers.start(stepId, title, duration),
                ),
                const SizedBox(height: 14),
              ],
              for (final timer in timers.items) ...[
                const JournalDivider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              timer.title,
                              style: TextStyle(color: context.colors.muted),
                            ),
                            Text(
                              timer.finished ? '时间到' : timer.display,
                              style: TextStyle(
                                color: context.colors.ink,
                                fontSize: 26,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: timer.running
                            ? '暂停'
                            : timer.finished
                            ? '重新开始'
                            : '继续',
                        icon: Icon(
                          timer.running
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                        onPressed: () => timer.running
                            ? timers.pause(timer)
                            : timers.resume(timer),
                      ),
                      IconButton(
                        tooltip: '重置',
                        icon: const Icon(Icons.restart_alt),
                        onPressed: () => timers.pause(timer, reset: true),
                      ),
                      IconButton(
                        tooltip: '移除计时',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          timers.remove(timer);
                          if (timers.items.isEmpty) Navigator.pop(context);
                        },
                      ),
                    ],
                  ),
                ),
              ],
              if (timers.approximate && timers.items.any((t) => t.running))
                TextButton(
                  onPressed: timers.alarmSettings,
                  child: const Text('后台提醒可能延迟，允许精确闹钟'),
                ),
              const SizedBox(height: 10),
              AppButton(
                onPress: () => Navigator.pop(context),
                variant: AppButtonVariant.secondary,
                child: const Text('收起'),
              ),
            ],
          ),
        );
      },
    ),
  ),
);

class _TimerDuration extends StatefulWidget {
  const _TimerDuration({required this.initial, required this.start});
  final int initial;
  final ValueChanged<int> start;
  @override
  State<_TimerDuration> createState() => _TimerDurationState();
}

class _TimerDurationState extends State<_TimerDuration> {
  late int _minutes = widget.initial;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: '减一分钟',
        onPressed: _minutes > 1 ? () => setState(() => _minutes--) : null,
        icon: const Icon(Icons.remove_circle_outline),
      ),
      Expanded(
        child: AppButton(
          onPress: () => widget.start(_minutes),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('开始计时 $_minutes 分钟'),
          ),
        ),
      ),
      IconButton(
        tooltip: '加一分钟',
        onPressed: () => setState(() => _minutes++),
        icon: const Icon(Icons.add_circle_outline),
      ),
    ],
  );
}

class TimerStrip extends ConsumerWidget {
  const TimerStrip({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(kitchenTimersProvider).items;
    if (items.isEmpty) return const SizedBox.shrink();
    final sorted = items.toList()
      ..sort((a, b) {
        int rank(KitchenTimer t) => t.finished
            ? 0
            : t.running
            ? 1
            : 2;
        return rank(a) != rank(b)
            ? rank(a) - rank(b)
            : a.remaining.compareTo(b.remaining);
      });
    final first = sorted.first;
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: colors.primarySoft,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showTimers(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                if (first.finished)
                  const ChefCat(pose: JellyPose.bell, size: 51)
                else
                  Icon(Icons.timer_outlined, color: colors.primary, size: 19),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    first.finished ? '时间到 · ${first.title}' : first.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.ink, fontSize: 13),
                  ),
                ),
                if (!first.running && !first.finished)
                  const Icon(Icons.pause_rounded, size: 16),
                if (!first.finished)
                  Text(
                    first.display,
                    style: TextStyle(
                      color: colors.primary,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                if (items.length > 1)
                  Text(
                    '  +${items.length - 1}',
                    style: TextStyle(color: colors.muted),
                  ),
                if (first.finished)
                  IconButton(
                    tooltip: '知道了',
                    icon: const Icon(Icons.check_rounded),
                    onPressed: () =>
                        ref.read(kitchenTimersProvider).remove(first),
                  )
                else
                  const SizedBox(
                    height: 44,
                    child: Icon(Icons.chevron_right, size: 18),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
