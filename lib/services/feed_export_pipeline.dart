import 'dart:io';
import 'dart:math';
import '../model/app_window_motion.dart';
import '../model/export_phase.dart';
import '../model/feed_timeline.dart';
import '../model/m3_motion.dart';
import '../model/project.dart';
import 'feed_capture_plan.dart';
import 'export_runner.dart';
import 'native_renderer.dart';
import 'project_asset_manifest.dart';
import 'project_store.dart';

class FeedExportPipeline {
  final ReelProject project;
  final ProjectStore store;
  final NativeRenderer renderer;
  final ExportRunner runner;
  final Future<void> Function(String path) onPrecache;
  final Future<String> Function(
    Directory dir,
    String name,
    double time, {
    bool overlay,
  })
  onCapture;
  final void Function(Map<String, String> posters) onPosters;

  const FeedExportPipeline({
    required this.project,
    required this.store,
    required this.renderer,
    required this.runner,
    required this.onPrecache,
    required this.onCapture,
    required this.onPosters,
  });

  Future<String> run() async {
    return ExportWorkspace.run(store.root!, 'feed', (workspace) async {
      final temp = workspace.directory;
      final posters = <String, String>{};
      final manifest = ProjectAssetManifest(project.toJson());
      for (final source in manifest.clipMedia(includeHome: true)) {
        if (runner.cancelled) throw const FormatException('Export cancelled');
        if (!await File(source.path).exists()) {
          throw FormatException(
            '“${source.mediaName}” is missing. Replace this media.',
          );
        }
      }
      for (final c in [
        ...project.clips,
        if (project.feed.homeMedia != null) project.feed.homeMedia!,
      ]) {
        if (runner.cancelled) throw const FormatException('Export cancelled');
        for (final end in [false, true]) {
          final path = await renderer.poster(
            c,
            position: end ? c.duration - .001 : 0,
          );
          posters['${c.id}:${end ? 'end' : 'start'}'] = path;
          await onPrecache(path);
        }
      }

      for (final c in project.clips) {
        if (c.post.avatarPath != null) await onPrecache(c.post.avatarPath!);
      }

      onPosters(posters);

      final clips = <Map<String, dynamic>>[],
          overlays = <String>[],
          frames = <List<String>>[],
          transitions = <double>[],
          overlayDurations = <double>[];
      final scenes = FeedTimeline.scenes(project);
      final searchExit = FeedTimeline.searchExitDuration(project);
      final totalFrames = scenes.fold<int>(0, (sum, scene) {
        final isPost = scene.kind == 'post';
        final postSearch = isPost && scene.postIndex == 0 ? searchExit : 0.0;
        final animated = isPost
            ? max(FeedTimeline.transition(project, scene.postIndex), postSearch)
            : scene.duration;
        return sum + (animated * M3Motion.exportFps).ceil() + 1;
      });

      var completedFrames = 0;
      for (var i = 0; i < scenes.length; i++) {
        final s = scenes[i];
        final isPost = s.kind == 'post';
        runner.updateStatus('Preparing scene ${i + 1} of ${scenes.length}…');
        final transition = isPost
            ? FeedTimeline.transition(project, s.postIndex)
            : 0.0;
        final postSearch = isPost && s.postIndex == 0 ? searchExit : 0.0;
        final animated = isPost ? max(transition, postSearch) : s.duration;
        final sceneFrames = <String>[];
        final cached = <String, String>{};

        for (
          var frame = 0;
          frame < (animated * M3Motion.exportFps).ceil();
          frame++
        ) {
          if (runner.cancelled) throw const FormatException('Export cancelled');
          final key = FeedCapturePlan.key(project, s, frame);
          final path = cached[key] ??= await onCapture(
            temp,
            'scene_${i}_$frame',
            s.start + frame / M3Motion.exportFps,
            overlay: true,
          );
          sceneFrames.add(path);
          completedFrames++;
          runner.updateProgress(completedFrames / totalFrames * .35);
        }

        final overlay = await onCapture(
          temp,
          'overlay_$i',
          s.start + min(s.duration - .001, animated + .001),
          overlay: true,
        );
        completedFrames++;
        overlays.add(overlay);
        frames.add(sceneFrames);
        transitions.add(transition);
        overlayDurations.add(animated);

        final isHome = s.kind.startsWith('home');
        final openingHome = s.kind == 'home-open';
        final homeWindowClip =
            isHome && project.feed.homeMedia == null && project.clips.isNotEmpty
            ? project.clips[openingHome ? 0 : project.clips.length - 1]
            : null;
        final liveHomeWindow = homeWindowClip != null && homeWindowClip.isTimed;
        final ReelClip? source = isPost
            ? project.clips[s.postIndex]
            : isHome
            ? (project.feed.homeMedia ??
                  (liveHomeWindow ? homeWindowClip : null))
            : null;

        if (source == null) {
          final base = await onCapture(temp, 'base_$i', s.start);
          clips.add(
            ReelClip(
              id: newId(),
              path: base,
              name: 'Scene',
              isVideo: false,
              duration: s.duration,
            ).toJson(),
          );
        } else {
          var trimStart = source.trimStart;
          if (liveHomeWindow &&
              !openingHome &&
              source.isVideo &&
              !source.isGif &&
              !source.effectiveEdits.active) {
            final endPos = source.trimStart + source.duration;
            trimStart =
                source.sourceDuration >= endPos + AppWindowMotion.closeSeconds
                ? endPos
                : max(source.trimStart, endPos - AppWindowMotion.closeSeconds);
          }
          clips.add({
            ...source.toJson(),
            'trimStart': trimStart,
            'duration': s.duration,
            'loopSource': !isPost && source.isTimed,
            'loopDuration': source.duration,
            if (!isPost) 'keepAudio': false,
            if (postSearch > 0) 'searchEnterDuration': postSearch,
            if (liveHomeWindow)
              'windowMotion': AppWindowMotion.nativeFrames(
                icon: project.feed.launchIcon,
                opening: openingHome,
                hold: project.feed.homeSeconds,
                duration: s.duration,
              ),
          });
        }
      }

      if (runner.cancelled) throw const FormatException('Export cancelled');

      runner.updatePhase(ExportPhase.encoding);
      runner.updateStatus('Encoding video…');
      runner.updateProgress(.35);
      runner.seek(0);

      workspace.watchProgress(renderer.progress, (value) {
        runner.updateStatus('Encoding video…');
        runner.seek(project.duration * value.clamp(0, 1));
        runner.updateProgress(.35 + .65 * value);
      });

      final path = await renderer.exportFeed(
        clips: clips,
        overlays: overlays,
        frames: frames,
        transitions: transitions,
        overlayDurations: overlayDurations,
        clipAudioVolume: project.clipAudioVolume,
        music: project.music,
      );

      if (runner.cancelled) throw const FormatException('Export cancelled');
      return path;
    });
  }
}
