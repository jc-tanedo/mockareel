import 'dart:typed_data';
import '../model/audio_mix.dart';
import '../model/feed_timeline.dart';
import '../model/m3_motion.dart';
import '../model/project.dart';
import '../model/template_layout.dart';

/// A prepared export sent to the Android renderer after media resolution.
class RenderPlan {
  final String template;
  final List<Map<String, dynamic>> clips;
  final List<String> overlays, posters, endPosters, introFrames;
  final List<List<String>> slideFrames;
  final List<List<String>>? sceneFrames;
  final List<double>? transitions, overlayDurations;
  final double clipAudioVolume, slideSeconds, introSeconds;
  final int? backgroundColor, progressColor;

  const RenderPlan({
    required this.template,
    required this.clips,
    required this.overlays,
    required this.posters,
    required this.endPosters,
    required this.clipAudioVolume,
    this.backgroundColor,
    this.progressColor,
    this.slideSeconds = .48,
    this.introSeconds = 0,
    this.introFrames = const [],
    this.slideFrames = const [],
    this.sceneFrames,
    this.transitions,
    this.overlayDurations,
  });

  Map<String, dynamic> toChannel({
    MusicTrack? music,
    int musicSourceMs = 0,
  }) => {
    'template': template,
    'clips': sceneFrames == null
        ? clips
        : [for (var i = 0; i < clips.length; i++) _sceneWithMotion(i)],
    'overlays': overlays,
    'posters': posters,
    'endPosters': endPosters,
    'layout': TemplateLayout.native,
    'clipAudioVolume': clipAudioVolume,
    if (backgroundColor != null) 'backgroundColor': backgroundColor,
    if (progressColor != null) 'progressColor': progressColor,
    if (sceneFrames == null) ...{
      'slideTransitions': [
        0.0,
        for (final clip in clips.skip(1))
          TemplateLayout.cardSlideDuration(
            slideSeconds,
            ((clip['duration'] as num) * 1000).truncate() / 1000,
          ),
      ],
      'slideSpring': [
        M3Motion.defaultSpatial.damping,
        M3Motion.defaultSpatial.stiffness,
        M3Motion.defaultSpatial.naturalSeconds,
      ],
      'sheetIntroSeconds': introSeconds,
      'introFrames': introFrames,
      'introOffsets': Float32List.fromList([
        for (var i = 0; i < introFrames.length; i++)
          TemplateLayout.sheetOffsetAt(i / M3Motion.exportFps, introSeconds),
      ]),
      if (slideFrames.isNotEmpty) 'slideFrames': slideFrames,
    } else ...{
      'sceneFrames': sceneFrames,
      'transitions': transitions,
      if (overlayDurations != null) 'overlayDurations': overlayDurations,
    },
    'music': music == null ? null : _musicPlan(music, musicSourceMs),
  };

  Map<String, dynamic> _sceneWithMotion(int index) {
    final clip = clips[index];
    final transition = transitions![index];
    final search = (clip['searchEnterDuration'] as num?)?.toDouble() ?? 0;
    return {
      ...clip,
      if (transition > 0)
        'entryFrames': Float32List.fromList([
          for (var f = 0; f < (transition * M3Motion.exportFps).ceil(); f++)
            FeedTimeline.entryOffset(f / M3Motion.exportFps, transition),
        ]),
      if (search > 0)
        'searchFrames': Float32List.fromList([
          for (var f = 0; f < (search * M3Motion.exportFps).ceil(); f++)
            FeedTimeline.searchEnterScale(f / M3Motion.exportFps / search),
        ]),
    };
  }

  Map<String, dynamic> _musicPlan(MusicTrack music, int sourceMs) {
    // Export has historically truncated each scene to milliseconds for audio.
    final reelMs = clips.fold<int>(
      0,
      (total, clip) => total + ((clip['duration'] as num) * 1000).truncate(),
    );
    final segments = AudioMix.planMusicSegments(
      sourceMs: sourceMs,
      trimStartMs: (music.trimStart * 1000).truncate(),
      reelMs: reelMs,
      loop: music.loop,
    );
    return {
      ...music.toJson(),
      'segments': [
        for (final segment in segments)
          {
            'startMs': segment.startMs,
            'endMs': segment.endMs,
            'timelineOffsetMs': segment.timelineOffsetMs,
          },
      ],
    };
  }
}
