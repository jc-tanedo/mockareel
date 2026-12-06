import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../model/audio_mix.dart';
import '../model/feed_timeline.dart';
import '../model/project.dart';
import '../model/template_layout.dart';
import '../theme/output_palette.dart';
import 'feed_canvas.dart';
import 'media_frame.dart';
import 'm3_wavy_progress.dart';
import 'music_playback.dart';
import 'place_overlay.dart';
import 'streetview_canvas.dart';
export 'place_overlay.dart';

/// Shares the monitor's playhead with the timeline dock.
class PreviewPlayhead extends ValueNotifier<double> {
  PreviewPlayhead() : super(0);

  ValueChanged<double>? _seek;

  void seek(double seconds) => _seek?.call(seconds);
}

class TimelinePreview extends StatefulWidget {
  final ReelProject project;
  final int selected;
  final double maxHeight;
  final bool startAtBeginning;
  final double? initialPosition;
  final bool loop;
  final bool autoPlay;
  final PreviewPlayhead? playhead;
  final List<Widget>? editorActions;
  final bool showScrubber;
  const TimelinePreview({
    super.key,
    required this.project,
    this.selected = 0,
    this.startAtBeginning = false,
    this.initialPosition,
    this.maxHeight = 420,
    this.loop = true,
    this.autoPlay = true,
    this.playhead,
    this.editorActions,
    this.showScrubber = true,
  });
  @override
  State<TimelinePreview> createState() => _TimelinePreviewState();
}

class _TimelinePreviewState extends State<TimelinePreview>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  double _base = 0, _position = 0;
  bool _userPaused = false;
  bool get _playing => _ticker.isActive;
  double get _duration => widget.project.duration;
  double get _selectedStart => widget.startAtBeginning
      ? 0
      : widget.project.isFeed
      ? widget.project.startOf(widget.selected) +
            (widget.project.clips.isEmpty
                ? 0
                : FeedTimeline.transition(widget.project, widget.selected))
      : widget.project.isStreetview
      ? widget.project.startOf(widget.selected)
      : widget.project.startOf(widget.selected) +
            TemplateLayout.transitionDuration(widget.project, widget.selected);

  void _reportPosition() => widget.playhead?.value = _position;

  void _syncPlayhead() {
    widget.playhead?._seek = _seek;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reportPosition();
    });
  }

  void _seek(double seconds) {
    _userPaused = true;
    _ticker.stop();
    setState(() => _position = seconds.clamp(0, _duration));
    _reportPosition();
  }

  void _pause() {
    _ticker.stop();
    if (mounted) setState(() {});
  }

  void _play() {
    if (widget.project.clips.isEmpty) return;
    _userPaused = false;
    if (_position >= _duration - .03) _position = 0;
    _base = _position;
    if (_ticker.isActive) _ticker.stop();
    _ticker.start();
    setState(() {});
    _reportPosition();
  }

  void _tick(Duration elapsed) {
    if (!mounted) return;
    if (_duration <= 0) {
      _ticker.stop();
      setState(() => _position = 0);
      _reportPosition();
      return;
    }
    final raw = _base + elapsed.inMicroseconds / 1000000;
    if (widget.loop) {
      final position = raw % _duration;
      setState(() => _position = position);
    } else {
      final position = min(_duration, raw);
      if (position >= _duration) _ticker.stop();
      setState(() => _position = position);
    }
    _reportPosition();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_tick);
    _position = widget.initialPosition ?? _selectedStart;
    _syncPlayhead();
  }

  @override
  void didUpdateWidget(TimelinePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    final mediaSelected =
        oldWidget.project.clips.isEmpty && widget.project.clips.isNotEmpty;

    if (oldWidget.project.id != widget.project.id) {
      _userPaused = false;
      _pause();
      _position = _selectedStart;
      if (mediaSelected && widget.autoPlay && !_userPaused && !_playing) {
        _play();
      }
    } else if (oldWidget.selected != widget.selected) {
      if (_playing) {
        _position = _selectedStart;
        _base = _selectedStart;
        _ticker.stop();
        _ticker.start();
        setState(() {});
      } else {
        _pause();
        _position = _selectedStart;
      }
    } else if (mediaSelected) {
      if (widget.autoPlay &&
          !_userPaused &&
          !_playing &&
          widget.project.clips.isNotEmpty) {
        _play();
      }
    }

    _position = _duration > 0 ? (_position.clamp(0, _duration)) : 0;
    if (_position >= _duration && _ticker.isActive && !widget.loop) {
      _pause();
    }
    if (oldWidget.playhead != widget.playhead &&
        oldWidget.playhead?._seek == _seek) {
      oldWidget.playhead?._seek = null;
    }
    _syncPlayhead();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  @override
  void dispose() {
    if (widget.playhead?._seek == _seek) widget.playhead?._seek = null;
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final editor = widget.editorActions != null;
    final canvas = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.maxHeight),
        child: AspectRatio(
          aspectRatio: 9 / 16,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: ReelCanvas(
                project: p,
                position: _position,
                playing: _playing,
              ),
            ),
          ),
        ),
      ),
    );
    final scrubber = Semantics(
      label: 'Preview position',
      container: true,
      child: Slider(
        value: min(_position, _duration),
        max: max(.01, _duration),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        semanticFormatterCallback: (value) =>
            '${value.toStringAsFixed(1)} seconds',
        onChangeStart: (_) {
          _userPaused = true;
          _pause();
        },
        onChanged: p.clips.isEmpty ? null : _seek,
      ),
    );
    final elapsed = Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Text(
        '${_position.toStringAsFixed(p.isStreetview ? 2 : 1)} / '
        '${_duration.toStringAsFixed(p.isStreetview ? 2 : 1)}s',
        style: theme.textTheme.labelSmall?.copyWith(
          fontSize: 11,
          color: colors.onSurfaceVariant,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (p.music != null)
          MusicPlayback(
            key: ValueKey(p.music!.path),
            track: p.music!,
            position: _position,
            totalDuration: _duration,
            playing: _playing,
          ),
        if (editor)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: canvas,
            ),
          )
        else
          canvas,
        Container(
          height: editor ? kMinInteractiveDimension : null,
          margin: editor ? null : const EdgeInsets.only(top: 4),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Restart preview',
                color: colors.onSurfaceVariant,
                onPressed: p.clips.isEmpty
                    ? null
                    : () {
                        if (_playing) {
                          _base = 0;
                          _ticker.stop();
                          _ticker.start();
                          setState(() => _position = 0);
                        } else {
                          setState(() => _position = 0);
                        }
                        _reportPosition();
                      },
                icon: const Icon(Icons.replay, size: 18),
              ),
              IconButton(
                tooltip: _playing ? 'Pause preview' : 'Play preview',
                color: colors.onSurface,
                onPressed: p.clips.isEmpty
                    ? null
                    : () {
                        if (_playing) {
                          _userPaused = true;
                          _pause();
                        } else {
                          _userPaused = false;
                          _play();
                        }
                      },
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow, size: 22),
              ),
              if (!editor) ...[
                Expanded(child: scrubber),
                elapsed,
              ] else if (widget.showScrubber && p.clips.isNotEmpty)
                Expanded(
                  child: LayoutBuilder(
                    builder: (_, bounds) => Row(
                      children: [
                        Expanded(child: scrubber),
                        if (bounds.maxWidth >= 148 &&
                            MediaQuery.textScalerOf(context).scale(11) <= 17)
                          elapsed,
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  child: Text(
                    'Preview',
                    style: theme.textTheme.labelMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ...?widget.editorActions,
            ],
          ),
        ),
      ],
    );
  }
}

class ReelCanvas extends StatelessWidget {
  final ReelProject project;
  final double position;
  final bool playing, overlayOnly, posterOnly, showTags, animateIntro;
  final String? heroPath;
  final Map<String, String> posters;
  const ReelCanvas({
    super.key,
    required this.project,
    this.position = 0,
    this.playing = false,
    this.overlayOnly = false,
    this.posterOnly = false,
    this.showTags = true,
    this.animateIntro = true,
    this.heroPath,
    this.posters = const {},
  });
  @override
  Widget build(BuildContext context) {
    final playbackActive = playing && position < project.duration;
    if (project.isStreetview) {
      return StreetviewCanvas(
        project: project,
        position: position,
        playing: playbackActive,
        overlayOnly: overlayOnly,
        posterOnly: posterOnly,
        posters: posters,
      );
    }
    if (project.isFeed) {
      return FeedCanvas(
        project: project,
        position: position,
        playing: playbackActive,
        overlayOnly: overlayOnly,
        posterOnly: posterOnly,
        posters: posters,
      );
    }
    final index = project.clipAt(position);
    final sheetOffset = animateIntro
        ? TemplateLayout.sheetOffset(project, position)
        : 0.0;
    final introProgress = animateIntro
        ? TemplateLayout.sheetRevealProgress(project, position)
        : 1.0;
    final slide = TemplateLayout.slideProgress(project, position);
    final starts = TemplateLayout.starts(project);
    final offset = TemplateLayout.offset(project, position);
    final visible = <Widget>[];
    if (!overlayOnly) {
      for (var i = max(0, index - 1); i < project.clips.length; i++) {
        final clip = project.clips[i];
        final x = starts[i] - offset,
            width = clip.cardWidth * TemplateLayout.galleryWidth;
        if (posterOnly) {
          if (x >= TemplateLayout.galleryWidth) break;
          if (x + width <= 0) continue;
        } else if (x >= TemplateLayout.galleryWidth && i > index + 1) {
          break;
        }
        final height = clip.cardHeight * TemplateLayout.galleryHeight;
        visible.add(
          Positioned(
            key: ValueKey('gallery-${clip.id}'),
            left: x,
            top: (TemplateLayout.galleryHeight - height) / 2,
            width: width,
            height: height,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(TemplateLayout.radius),
              // Live cards keep one stable player as they move from
              // upcoming to active to outgoing. Capture/poster mode retains
              // still images.
              child: !posterOnly
                  ? MediaFrame(
                      key: ValueKey(clip.id),
                      clip: clip,
                      position: i < index
                          ? clip.duration
                          : i == index
                          ? (position - project.startOf(i)).clamp(
                              0,
                              clip.duration,
                            )
                          : 0,
                      playing: i == index && playbackActive,
                      volume: AudioMix.clipVolume(project, clip),
                    )
                  : ClipPoster(
                      key: ValueKey('poster-${clip.id}-${i < index}'),
                      clip: clip,
                      position: i < index ? clip.duration : 0,
                      resolvedPath: posters[clip.id],
                    ),
            ),
          ),
        );
      }
    }
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 360,
        height: 640,
        child: Stack(
          children: [
            if (!overlayOnly)
              Positioned(
                left: TemplateLayout.galleryLeft,
                top: TemplateLayout.galleryTop + sheetOffset,
                width: TemplateLayout.galleryWidth,
                height: TemplateLayout.galleryHeight,
                child: ClipRect(
                  child: ColoredBox(
                    color: OutputPalette(dark: project.darkOutput).surface,
                    child: Stack(
                      children: visible.isEmpty
                          ? [
                              const Center(
                                child: Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 50,
                                  color: Color(0xff7a9294),
                                ),
                              ),
                            ]
                          : visible,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: PlaceOverlay(
                project: project,
                index: max(0, index),
                previousIndex: slide.from,
                slideProgress: slide.progress,
                introProgress: introProgress,
                heroPath: heroPath,
                showTags: showTags,
                sheetOffset: sheetOffset,
              ),
            ),
            if (!overlayOnly && index >= 0)
              Positioned(
                left: TemplateLayout.galleryLeft,
                top:
                    TemplateLayout.galleryTop +
                    sheetOffset +
                    TemplateLayout.galleryHeight -
                    8,
                width: TemplateLayout.galleryWidth,
                height: 8,
                child: ClipRect(
                  child: Stack(
                    children: [
                      Positioned(
                        left: starts[index] - offset,
                        top: 0,
                        width:
                            project.clips[index].cardWidth *
                            TemplateLayout.galleryWidth,
                        height: 8,
                        child: CustomPaint(
                          painter: M3WavyProgressPainter(
                            progress:
                                ((position - project.startOf(index)) /
                                        project.clips[index].duration)
                                    .clamp(0.0, 1.0),
                            phase:
                                (position - project.startOf(index)) * 3.2 * pi,
                            color: OutputPalette(
                              dark: project.darkOutput,
                            ).progress,
                            strokeWidth: 2.8,
                            waveLength: 14.0,
                            waveAmplitude: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
