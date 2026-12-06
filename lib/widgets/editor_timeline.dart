import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model/feed_timeline.dart';
import '../model/m3_motion.dart';
import '../model/project.dart';
import '../model/streetview_timeline.dart';
import 'clip_strip.dart';
import 'reel_preview.dart';
import 'studio_chrome.dart';

/// A dock for the reel's single media sequence, on the same clock as preview.
class EditorTimeline extends StatefulWidget {
  final ReelProject project;
  final PreviewPlayhead playhead;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final void Function(int index, int delta)? onMove;

  const EditorTimeline({
    super.key,
    required this.project,
    required this.playhead,
    required this.selectedIndex,
    required this.onSelect,
    required this.onMove,
  });

  @override
  State<EditorTimeline> createState() => _EditorTimelineState();
}

class _EditorTimelineState extends State<EditorTimeline> {
  static const _rulerHeight = 28.0;
  static const _laneHeight = 48.0;
  final _scroll = ScrollController();
  final _rulerFocus = FocusNode(debugLabel: 'Timeline ruler');

  double get _offset => _scroll.hasClients ? _scroll.offset : 0;

  @override
  void dispose() {
    _scroll.dispose();
    _rulerFocus.dispose();
    super.dispose();
  }

  List<double> _starts(ReelProject project) {
    if (project.isStreetview) {
      return [
        for (final scene in StreetviewTimeline.scenes(project))
          if (scene.kind == 'media') scene.start,
      ];
    }
    if (project.isFeed) {
      return [
        for (final scene in FeedTimeline.scenes(project))
          if (scene.kind == 'post') scene.start,
      ];
    }
    final starts = <double>[];
    var time = 0.0;
    for (final clip in project.clips) {
      starts.add(time);
      time += clip.duration;
    }
    return starts;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final project = widget.project;
    final duration = project.duration;
    final playhead = widget.playhead;
    final label = theme.textTheme.labelMedium;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: StudioGradients.well(colors),
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(gradient: StudioGradients.bar(colors)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: ValueListenableBuilder(
                      valueListenable: playhead,
                      builder: (_, seconds, _) => Row(
                        children: [
                          Text(
                            _timecode(seconds),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.primary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${_frameAt(seconds)} · ${M3Motion.exportFps} fps',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('Timeline', style: label),
                ],
              ),
            ),
          ),
          SizedBox(
            height: _rulerHeight + _laneHeight,
            child: Row(
              children: [
                SizedBox(
                  width: 52,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: SizedBox(
                      height: _laneHeight,
                      child: Center(
                        child: Text(
                          'Media',
                          style: label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final scale = math.max(
                        54.0,
                        bounds.maxWidth / math.max(duration, 1),
                      );
                      void seekAt(double x) {
                        _rulerFocus.requestFocus();
                        playhead.seek((x + _offset) / scale);
                      }

                      Widget ruler(double seconds) {
                        final frame = _frameAt(seconds);
                        final previous = math.max(
                          0.0,
                          (frame - 1) / M3Motion.exportFps,
                        );
                        final next = math.min(
                          duration,
                          (frame + 1) / M3Motion.exportFps,
                        );
                        return Semantics(
                          container: true,
                          label: 'Timeline ruler',
                          slider: true,
                          value: _timecode(seconds),
                          increasedValue: _timecode(next),
                          decreasedValue: _timecode(previous),
                          onIncrease: () => playhead.seek(next),
                          onDecrease: () => playhead.seek(previous),
                          child: CallbackShortcuts(
                            bindings: {
                              const SingleActivator(
                                LogicalKeyboardKey.arrowLeft,
                              ): () =>
                                  playhead.seek(previous),
                              const SingleActivator(
                                LogicalKeyboardKey.arrowRight,
                              ): () =>
                                  playhead.seek(next),
                            },
                            child: Focus(
                              focusNode: _rulerFocus,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (details) =>
                                    seekAt(details.localPosition.dx),
                                onHorizontalDragUpdate: (details) =>
                                    seekAt(details.localPosition.dx),
                                child: const SizedBox(
                                  height: _rulerHeight,
                                  width: double.infinity,
                                ),
                              ),
                            ),
                          ),
                        );
                      }

                      return Stack(
                        children: [
                          Column(
                            children: [
                              ValueListenableBuilder(
                                valueListenable: playhead,
                                builder: (_, seconds, _) => ruler(seconds),
                              ),
                              Expanded(
                                child: ClipStrip(
                                  project: project,
                                  controller: _scroll,
                                  starts: _starts(project),
                                  pixelsPerSecond: scale,
                                  selectedIndex: widget.selectedIndex,
                                  onSelectClip: widget.onSelect,
                                  onMoveClip: widget.onMove,
                                ),
                              ),
                            ],
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: ListenableBuilder(
                                listenable: Listenable.merge([
                                  playhead,
                                  _scroll,
                                ]),
                                builder: (context, _) => CustomPaint(
                                  painter: _TimelineTicks(
                                    scale: scale,
                                    offset: _offset,
                                    seconds: playhead.value,
                                    duration: duration,
                                    line: colors.outlineVariant,
                                    accent: colors.primary,
                                    text: label?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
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

int _frameAt(double seconds) => (seconds * M3Motion.exportFps).round();

String _timecode(double seconds) {
  final frames = _frameAt(seconds);
  final wholeSeconds = frames ~/ M3Motion.exportFps;
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(wholeSeconds ~/ 3600)}:${two(wholeSeconds ~/ 60 % 60)}:'
      '${two(wholeSeconds % 60)}:${two(frames % M3Motion.exportFps)}';
}

class _TimelineTicks extends CustomPainter {
  final double scale, offset, seconds, duration;
  final Color line, accent;
  final TextStyle? text;

  const _TimelineTicks({
    required this.scale,
    required this.offset,
    required this.seconds,
    required this.duration,
    required this.line,
    required this.accent,
    required this.text,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    const bottom = _EditorTimelineState._rulerHeight;
    final tick = Paint()..color = line;
    final step = [
      .125,
      .25,
      .5,
      1.0,
      2.0,
    ].firstWhere((value) => value * scale >= 54);
    final minor = step / 4;
    final last = math.min(duration, (offset + size.width) / scale);
    for (
      var index = (offset / scale / minor).ceil();
      index * minor <= last;
      index++
    ) {
      final time = index * minor;
      final x = time * scale - offset;
      final major = index % 4 == 0;
      canvas.drawLine(
        Offset(x, bottom - (major ? 8 : 4)),
        Offset(x, bottom),
        tick,
      );
      if (major) {
        final label = TextPainter(
          text: TextSpan(
            text: '${time.toStringAsFixed(step < 1 ? 2 : 0)}s',
            style: text,
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(canvas, Offset(x + 3, 5));
        label.dispose();
      }
    }
    canvas.drawLine(const Offset(0, bottom), Offset(size.width, bottom), tick);
    final x = (seconds * scale - offset)
        .clamp(-size.width, size.width * 2)
        .toDouble();
    final cursor = Paint()..color = accent;
    canvas.drawLine(Offset(x, bottom - 6), Offset(x, size.height), cursor);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(x, bottom - 7), width: 7, height: 6),
      cursor,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TimelineTicks oldDelegate) =>
      oldDelegate.scale != scale ||
      oldDelegate.offset != offset ||
      oldDelegate.seconds != seconds ||
      oldDelegate.duration != duration ||
      oldDelegate.line != line ||
      oldDelegate.accent != accent ||
      oldDelegate.text != text;
}
