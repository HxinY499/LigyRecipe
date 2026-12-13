import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';

Future<void> showStepTimer(
  BuildContext context, {
  required int minutes,
  required String title,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _StepTimerDialog(minutes: minutes, title: title),
  );
}

class _StepTimerDialog extends StatefulWidget {
  const _StepTimerDialog({required this.minutes, required this.title});

  final int minutes;
  final String title;

  @override
  State<_StepTimerDialog> createState() => _StepTimerDialogState();
}

class _StepTimerDialogState extends State<_StepTimerDialog> {
  late int _remaining = widget.minutes * 60;
  Timer? _timer;
  var _finished = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    if (_remaining <= 0 || _timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining <= 1) {
        _timer?.cancel();
        _timer = null;
        setState(() {
          _remaining = 0;
          _finished = true;
        });
        showAppToast(context, message: '时间到', level: AppToastLevel.success);
        return;
      }
      setState(() => _remaining -= 1);
    });
    setState(() => _finished = false);
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
    setState(() {});
  }

  void _reset() {
    _timer?.cancel();
    _timer = null;
    setState(() {
      _remaining = widget.minutes * 60;
      _finished = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final minutes = (_remaining ~/ 60).toString().padLeft(2, '0');
    final seconds = (_remaining % 60).toString().padLeft(2, '0');
    final running = _timer != null;
    return Dialog(
      backgroundColor: colors.surface,
      shape: context.radii.sheetShape,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _finished ? '时间到' : '计时 ${widget.minutes} 分钟',
              style: TextStyle(fontSize: 13, color: colors.muted),
            ),
            const SizedBox(height: 12),
            Text(
              '$minutes:$seconds',
              style: TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w700,
                color: colors.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    onPress: running ? _pause : _start,
                    child: Text(running ? '暂停' : '开始'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppButton(
                    onPress: _reset,
                    variant: AppButtonVariant.secondary,
                    child: const Text('重置'),
                  ),
                ),
              ],
            ),
            AppButton(
              onPress: () => Navigator.pop(context),
              variant: AppButtonVariant.ghost,
              child: const Text('关闭'),
            ),
          ],
        ),
      ),
    );
  }
}
