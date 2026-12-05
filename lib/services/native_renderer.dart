import 'dart:io';
import 'package:flutter/services.dart';
import '../model/project.dart';
import '../theme/output_palette.dart';
import 'gif_media.dart';
import 'gif_videos.dart';
import 'media_edits.dart';
import 'media_preparation_queue.dart';
import 'render_plan.dart';

class NativeRenderer {
  static const channel = MethodChannel('dev.mockareel/render');
  static const events = EventChannel('dev.mockareel/render-progress');
  int _generation = 0;
  Stream<double> get progress =>
      events.receiveBroadcastStream().map((e) => (e as num).toDouble());
  Future<Map<String, dynamic>> inspect(String path) async =>
      Map<String, dynamic>.from(
        await channel.invokeMethod<Map>('inspect', {'path': path}) ?? {},
      );
  Future<List<double>?> mediaCoordinates(ReelClip clip) async {
    try {
      return await channel.invokeListMethod<double>('mediaCoordinates', {
        'path': clip.path,
        'video': clip.isVideo,
      });
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<String> thumbnail(String path, double seconds) async => (await channel
      .invokeMethod<String>('thumbnail', {'path': path, 'seconds': seconds}))!;
  Future<String> poster(ReelClip clip, {double position = 0}) async {
    clip = await EditedMedia.instance.prepare(clip);
    if (clip.isGif) {
      final video = await GifVideos.instance.video(clip);
      return thumbnail(video, position.clamp(0, clip.duration - .001));
    }
    return clip.isVideo
        ? thumbnail(
            clip.path,
            clip.trimStart + position.clamp(0, clip.duration - .001),
          )
        : clip.path;
  }

  Future<Map<String, dynamic>> _source(ReelClip clip) async {
    clip = await EditedMedia.instance.prepare(clip);
    await GifMedia.hydrate(clip);
    if (!clip.isGif) return clip.toJson();
    final path = await GifVideos.instance.video(clip);
    return {
      ...clip.toJson(),
      'path': path,
      'isVideo': true,
      'trimStart': 0.0,
      'sourceDuration': clip.duration,
    };
  }

  Future<String> export(
    ReelProject project,
    List<String> overlays, {
    List<String> introFrames = const [],
    List<List<String>> slideFrames = const [],
  }) async {
    final generation = ++_generation;
    final clips = <Map<String, dynamic>>[],
        starts = <String>[],
        ends = <String>[];
    for (final clip in project.clips) {
      clips.add(await _source(clip));
      starts.add(await poster(clip));
      ends.add(await poster(clip, position: clip.duration - .001));
      _checkGeneration(generation);
    }
    final palette = OutputPalette(dark: project.darkOutput);
    return _exportPlan(
      RenderPlan(
        template: project.template,
        clips: clips,
        overlays: overlays,
        posters: starts,
        endPosters: ends,
        backgroundColor: palette.surface.toARGB32(),
        progressColor: palette.progress.toARGB32(),
        slideSeconds: project.slideSeconds,
        clipAudioVolume: project.clipAudioVolume,
        introSeconds: introFrames.isEmpty ? 0 : project.sheetIntroSeconds,
        introFrames: introFrames,
        slideFrames: slideFrames,
      ),
      project.music,
      generation,
    );
  }

  Future<String> exportFeed({
    required List<Map<String, dynamic>> clips,
    required List<String> overlays,
    required List<List<String>> frames,
    required List<double> transitions,
    List<double>? overlayDurations,
    String template = 'tiktok-feed',
    double clipAudioVolume = 0,
    MusicTrack? music,
  }) async {
    final generation = ++_generation;
    final sources = <Map<String, dynamic>>[], posters = <String>[];
    for (final c in clips) {
      final loop = c['loopSource'] == true;
      final clip = ReelClip.fromJson({
        ...c,
        if (loop) 'duration': c['loopDuration'],
      });
      final source = await _source(clip);
      sources.add({...c, ...source, 'duration': c['duration']});
      posters.add(await poster(clip));
      _checkGeneration(generation);
    }
    return _exportPlan(
      RenderPlan(
        template: template,
        clips: sources,
        overlays: overlays,
        posters: posters,
        endPosters: posters,
        sceneFrames: frames,
        transitions: transitions,
        overlayDurations: overlayDurations,
        clipAudioVolume: clipAudioVolume,
      ),
      music,
      generation,
    );
  }

  Future<String> _exportPlan(
    RenderPlan plan,
    MusicTrack? music,
    int generation,
  ) async {
    final path = await MediaPreparationQueue.run(() async {
      _checkGeneration(generation);
      var musicSourceMs = 0;
      if (music != null) {
        final Map<String, dynamic> info;
        try {
          info = await inspect(music.path);
        } on PlatformException {
          if (!await File(music.path).exists()) {
            throw const FormatException(
              'The music file is missing. Replace or remove it in Audio.',
            );
          }
          rethrow;
        }
        if (info['hasAudio'] != true) {
          throw const FormatException('The selected file has no audio track');
        }
        musicSourceMs = ((info['duration'] as num) * 1000).truncate();
      }
      _checkGeneration(generation);
      return channel.invokeMethod<String>(
        'export',
        plan.toChannel(music: music, musicSourceMs: musicSourceMs),
      );
    });
    if (path == null) throw StateError('The renderer did not return a video.');
    return path;
  }

  void _checkGeneration(int generation) {
    if (generation != _generation) {
      throw PlatformException(code: 'CANCELLED', message: 'Export cancelled');
    }
  }

  Future<void> cancel() {
    _generation++;
    return Future.wait<void>([
      channel.invokeMethod<void>('cancel'),
      GifVideos.instance.cancel(),
      EditedMedia.instance.cancel(),
    ]).then((_) {});
  }

  Future<String> saveToGallery(String path) async =>
      (await channel.invokeMethod<String>('saveToGallery', {'path': path}))!;
}
