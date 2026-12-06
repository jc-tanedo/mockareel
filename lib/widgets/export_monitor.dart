import 'dart:async';

import 'package:flutter/material.dart';

import '../model/export_phase.dart';
import 'studio_chrome.dart';
export '../model/export_phase.dart';

/// A shared export workspace. The scene preview uses still media, so it never
/// opens a competing video decoder while the native encoder is running.
class ExportMonitor extends StatefulWidget {
  final String title, status, format;
  final ExportPhase phase;
  final double? progress;
  final double position, duration;
  final Widget preview;
  final VoidCallback? onCancel;

  const ExportMonitor({
    super.key,
    required this.title,
    required this.status,
    required this.phase,
    required this.progress,
    required this.position,
    required this.duration,
    required this.preview,
    this.format = 'H.264 · 1080 × 1920 · 60 fps',
    this.onCancel,
  });

  @override
  State<ExportMonitor> createState() => _ExportMonitorState();
}

class _ExportMonitorState extends State<ExportMonitor> {
  final _clock = Stopwatch()..start();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock.stop();
    super.dispose();
  }

  static String _time(double seconds) {
    final total = seconds.floor();
    return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surface,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              key: const ValueKey('export-monitor-header'),
              height: kMinInteractiveDimension,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                gradient: StudioGradients.bar(colors),
                border: Border(
                  bottom: BorderSide(color: colors.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLowest,
                      border: Border.all(color: colors.outlineVariant),
                    ),
                    child: Icon(
                      Icons.video_settings_rounded,
                      color: colors.primary,
                      size: 15,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Export',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLowest,
                      border: Border.all(color: colors.outlineVariant),
                    ),
                    child: Text(
                      '1 JOB',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: StudioGradients.well(colors),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 700;
                    final previewHeight = wide
                        ? (constraints.maxHeight - 56).clamp(160.0, 480.0)
                        : (constraints.maxHeight * .42).clamp(120.0, 320.0);
                    final scene = Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: previewHeight,
                          child: AspectRatio(
                            aspectRatio: 9 / 16,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: colors.outlineVariant,
                                ),
                              ),
                              child: ClipRect(
                                child: ColoredBox(
                                  color: Colors.black,
                                  child: widget.preview,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'SCENE PREVIEW · ${_time(widget.position)} / ${_time(widget.duration)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontSize: 10,
                            letterSpacing: 1,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    );
                    final job = _job(context);
                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: scene,
                              ),
                            ),
                          ),
                          const VerticalDivider(width: 1),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: EdgeInsets.zero,
                              child: job,
                            ),
                          ),
                        ],
                      );
                    }
                    return SingleChildScrollView(
                      padding: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Center(child: scene),
                          ),
                          const Divider(height: 1),
                          job,
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _job(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final value = widget.progress?.clamp(0.0, 1.0);
    return Container(
      key: const ValueKey('export-monitor-job-panel'),
      decoration: BoxDecoration(
        gradient: StudioGradients.panel(colors),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: StudioGradients.bar(colors),
              border: Border(bottom: BorderSide(color: colors.outlineVariant)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLowest,
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Icon(
                    Icons.movie_outlined,
                    color: colors.primary,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.format,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  value == null ? 'Starting…' : '${(value * 100).floor()}%',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              border: Border(bottom: BorderSide(color: colors.outlineVariant)),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0)
                      Container(width: 1, color: colors.outlineVariant),
                    Expanded(
                      child: _PhaseCell(
                        label: const ['Prepare', 'Encode', 'Finish'][i],
                        completed: i < widget.phase.index,
                        active: i == widget.phase.index,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (value != null)
                  Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLowest,
                      border: Border.all(color: colors.outlineVariant),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: value,
                        heightFactor: 1,
                        child: ColoredBox(color: colors.primary),
                      ),
                    ),
                  )
                else
                  LinearProgressIndicator(
                    value: null,
                    minHeight: 6,
                    borderRadius: BorderRadius.zero,
                    color: colors.primary,
                    backgroundColor: colors.surfaceContainerHighest,
                  ),
                const SizedBox(height: 10),
                Text(
                  widget.status,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurface,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 8, 6),
            decoration: BoxDecoration(
              gradient: StudioGradients.bar(colors),
              border: Border(top: BorderSide(color: colors.outlineVariant)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Elapsed ${_time(_clock.elapsedMilliseconds / 1000)}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurface,
                          fontSize: 11,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        'Exports continue in the background',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: widget.onCancel,
                  icon: const Icon(Icons.close, size: 15),
                  label: const Text('Cancel export'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhaseCell extends StatelessWidget {
  final String label;
  final bool completed;
  final bool active;

  const _PhaseCell({
    required this.label,
    required this.completed,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        gradient: active ? StudioGradients.activeTab(colors) : null,
        border: Border(
          bottom: BorderSide(
            color: active ? colors.primary : Colors.transparent,
            width: 2,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            completed ? Icons.check : Icons.circle,
            size: completed ? 12 : 7,
            color: (completed || active) ? colors.primary : colors.outline,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active
                    ? colors.primary
                    : completed
                    ? colors.onSurface
                    : colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
