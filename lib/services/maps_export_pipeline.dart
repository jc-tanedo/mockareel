import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:share_plus/share_plus.dart';
import '../features/streetview_3d/data/orbit_scene_loader.dart';
import '../features/streetview_3d/model/orbit_journey.dart';
import '../features/streetview_3d/model/orbit_wall_placement.dart';
import '../model/export_phase.dart';
import '../model/m3_motion.dart';
import '../model/project.dart';
import '../model/streetview_motion.dart';
import '../model/streetview_timeline.dart';
import '../model/template_layout.dart';
import 'export_maps.dart';
import 'export_runner.dart';
import 'native_renderer.dart';
import 'project_asset_manifest.dart';
import 'project_store.dart';
import 'streetview_capture_plan.dart';

class MapsExportPipeline {
  final ReelProject project;
  final ProjectStore store;
  final NativeRenderer renderer;
  final ExportRunner runner;
  final OrbitExportScenes orbitScenes;
  final Future<void> Function(String path) onPrecache;
  final Future<Uint8List> Function() onCapturePng;
  final void Function(int index) onCaptureIndex;
  final void Function(double? position) onCapturePosition;
  final void Function(bool snapshot) onCaptureSnapshot;
  final void Function(Map<String, String> posters) onCapturePosters;
  final void Function(String? heroPath) onCaptureHeroPath;

  const MapsExportPipeline({
    required this.project,
    required this.store,
    required this.renderer,
    required this.runner,
    required this.orbitScenes,
    required this.onPrecache,
    required this.onCapturePng,
    required this.onCaptureIndex,
    required this.onCapturePosition,
    required this.onCaptureSnapshot,
    required this.onCapturePosters,
    required this.onCaptureHeroPath,
  });

  Future<Map<String, String>> prepareCapture({bool snapshot = false}) async {
    final missingClip = project.firstMissingMapClip;
    if (missingClip != null) {
      throw FormatException(
        '${project.isStreetview3d ? 'Fetch 3D geometry' : 'Capture a map'} for clip ${missingClip + 1} (“${project.clips[missingClip].name}”) before exporting.',
      );
    }
    if (project.needsMapHeader) {
      throw const FormatException(
        'Load a Google map or upload a map image in Place before exporting.',
      );
    }
    final hero = project.headerMode == 'photo' ? project.heroClip : null;
    String? heroPath = project.headerMode == 'map'
        ? project.mapHeaderPath
        : null;
    if (heroPath != null) await onPrecache(heroPath);
    if (hero != null) {
      heroPath = await renderer.poster(hero);
      await onPrecache(heroPath);
    }
    final paths = <String, String>{};
    if (snapshot) {
      for (final c in project.clips) {
        if (runner.cancelled) throw const FormatException('Export cancelled');
        paths[c.id] = await renderer.poster(c);
        await onPrecache(paths[c.id]!);
        if (project.isStreetview) {
          paths['${c.id}:end'] = await renderer.poster(
            c,
            position: c.duration - .001,
          );
          await onPrecache(paths['${c.id}:end']!);
          if (project.isStreetview3d) {
            if (c.streetview.mapPath != null) {
              await orbitScenes.load(c.streetview.mapPath!);
            }
            if (c.streetview.walking && !c.isTimed) {
              for (final layer in c.streetview.walkLayers) {
                await onPrecache(layer);
              }
            }
          } else if (c.streetview.mapPath != null) {
            await onPrecache(c.streetview.mapPath!);
          }
        }
      }
    }
    onCaptureHeroPath(heroPath);
    onCaptureSnapshot(snapshot);
    onCapturePosters(paths);
    return paths;
  }

  Future<void> runExportPng({
    required bool snapshot,
    required int selectedIndex,
  }) async {
    await prepareCapture(snapshot: snapshot);
    if (runner.cancelled) throw const FormatException('Export cancelled');
    onCaptureIndex(selectedIndex);
    final path = project.clips
        .elementAtOrNull(selectedIndex)
        ?.streetview
        .mapPath;
    if (snapshot && project.isStreetview3d && path != null) {
      await orbitScenes.prepareFrame(path);
    }
    final bytes = await onCapturePng();
    final kind = snapshot ? 'snapshot' : 'template';
    final file = File('${store.root!.path}/exports/$kind-${newId()}.png');
    await file.writeAsBytes(bytes);
    if (runner.cancelled) return;
    final subjectLabel = snapshot ? 'snapshot' : 'transparent template';
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        subject: '${project.title} — $subjectLabel',
      ),
    );
  }

  Future<String> runExport() async {
    final manifest = ProjectAssetManifest(project.toJson());
    for (final source in manifest.clipMedia()) {
      if (!await File(source.path).exists()) {
        throw Exception(
          '“${source.mediaName}” is missing. Remove or replace that clip.',
        );
      }
    }

    return ExportWorkspace.run(store.root!, 'overlay', (workspace) async {
      final temp = workspace.directory;
      final posters = await prepareCapture(snapshot: true);
      if (runner.cancelled) throw const FormatException('Export cancelled');
      onCaptureSnapshot(false);

      if (project.isStreetview) {
        return _exportStreetview(workspace, posters);
      }

      final overlays = <String>[];
      for (var i = 0; i < project.clips.length; i++) {
        if (runner.cancelled) throw const FormatException('Export cancelled');
        onCaptureIndex(i);
        runner.seek(project.startOf(i));
        runner.updateStatus(
          'Preparing clip ${i + 1} of ${project.clips.length}…',
        );
        runner.updateProgress(.10 * i / project.clips.length);

        final data = await onCapturePng();
        final file = File('${temp.path}/$i.png');
        await file.writeAsBytes(data);
        overlays.add(file.path);
      }

      final introFrames = <String>[];
      final maxFrame =
          (min(project.sheetIntroSeconds, project.duration) *
                  M3Motion.exportFps)
              .ceil();
      for (var frame = 0; frame < maxFrame; frame++) {
        if (runner.cancelled) throw const FormatException('Export cancelled');
        final position = frame / M3Motion.exportFps;
        onCapturePosition(position);
        runner.seek(position);
        runner.updateStatus('Preparing opening animation…');
        runner.updateProgress(.10 + .12 * frame / max(1, maxFrame));
        onCaptureIndex(max(0, project.clipAt(position)));

        final file = File('${temp.path}/intro_$frame.png');
        await file.writeAsBytes(await onCapturePng());
        introFrames.add(file.path);
      }

      final slideFrames = <List<String>>[];
      final totalSlideFrames = List.generate(
        project.clips.length,
        (i) => i == 0
            ? 0
            : (TemplateLayout.transitionDuration(project, i) *
                      M3Motion.exportFps)
                  .ceil(),
      ).fold<int>(0, (sum, n) => sum + n);
      var capturedSlides = 0;
      for (var i = 0; i < project.clips.length; i++) {
        if (i == 0) {
          slideFrames.add(const []);
          continue;
        }
        final slideDur = TemplateLayout.transitionDuration(project, i);
        final count = (slideDur * M3Motion.exportFps).ceil();
        final list = <String>[];
        for (var frame = 0; frame < count; frame++) {
          if (runner.cancelled) throw const FormatException('Export cancelled');
          final position = project.startOf(i) + frame / M3Motion.exportFps;
          onCapturePosition(position);
          runner.seek(position);
          runner.updateStatus('Preparing card transition $i…');
          runner.updateProgress(
            .22 + .13 * capturedSlides / max(1, totalSlideFrames),
          );
          onCaptureIndex(i);

          final file = File('${temp.path}/slide_${i}_$frame.png');
          await file.writeAsBytes(await onCapturePng());
          list.add(file.path);
          capturedSlides++;
        }
        slideFrames.add(list);
      }

      onCapturePosition(null);
      runner.updatePhase(ExportPhase.encoding);
      runner.seek(0);
      runner.updateProgress(.35);
      runner.updateStatus('Encoding video…');

      if (runner.cancelled) throw const FormatException('Export cancelled');

      workspace.watchProgress(renderer.progress, (value) {
        runner.updateProgress(.35 + .65 * value);
        runner.seek(project.duration * value.clamp(0, 1));
        runner.updateStatus('Encoding video…');
      });

      final path = await renderer.export(
        project,
        overlays,
        introFrames: introFrames,
        slideFrames: slideFrames,
      );

      if (runner.cancelled) throw const FormatException('Export cancelled');
      return path;
    });
  }

  Future<String> _exportStreetview(
    ExportWorkspace workspace,
    Map<String, String> posters,
  ) async {
    final temp = workspace.directory;
    if (project.isStreetview3d) {
      OrbitWallPlacement().ensureDistinct(project.clips, {
        for (final clip in project.clips)
          if (orbitScenes.sceneFor(clip.streetview.mapPath) case final scene?)
            clip.streetview.mapPath!: scene,
      });
    }
    final journey = OrbitJourney(project.clips, orbitScenes.sceneFor);
    final scenes = StreetviewTimeline.scenes(project);
    final clips = <Map<String, dynamic>>[];
    final overlays = <String>[];
    final frames = <List<String>>[];
    final overlayDurations = <double>[];

    for (var i = 0; i < scenes.length; i++) {
      final scene = scenes[i];
      final clip = project.clips[scene.mediaIndex];
      final orbit = project.isStreetview3d;
      final media = scene.kind == 'media';
      final followsMap =
          !orbit &&
          media &&
          StreetviewTimeline.followsMap(project, scene.mediaIndex);
      // Whole-project precaching can evict early assets on longer reels.
      // Decode this scene's actual pixels immediately before its first paint;
      // otherwise a resolved Image.file can still capture a transparent frame.
      if (orbit && clip.streetview.mapPath != null) {
        await orbitScenes.prepareFrame(clip.streetview.mapPath!);
        final nextPath =
            (scene.kind == 'arrow' || scene.kind == 'back') &&
                scene.mediaIndex + 1 < project.clips.length
            ? project.clips[scene.mediaIndex + 1].streetview.mapPath
            : null;
        if (nextPath != null) {
          await orbitScenes.prepareFrame(nextPath);
        }
      }
      final nextMap =
          orbit &&
              scene.kind == 'back' &&
              scene.mediaIndex + 1 < project.clips.length
          ? project.clips[scene.mediaIndex + 1]
          : clip;
      final overview = project.streetview.locationFor(nextMap)?.overviewPath;
      final assets = <String>{
        if (overview != null &&
            (scene.kind == 'map' ||
                scene.kind == 'ending-map' ||
                scene.kind == 'back'))
          overview,
        if (orbit && !clip.isTimed && clip.streetview.walking)
          ...clip.streetview.walkLayers,
        if (orbit &&
            scene.kind == 'arrow' &&
            project.clips[scene.mediaIndex + 1].streetview.walking)
          ...project.clips[scene.mediaIndex + 1].streetview.walkLayers,
        if (scene.kind == 'map' || (orbit && media && !clip.isTimed))
          posters[clip.id]!,
        if (scene.kind == 'ending-map' ||
            scene.kind == 'back' ||
            scene.kind == 'arrow')
          posters['${clip.id}:end']!,
        if (scene.kind == 'arrow' || nextMap != clip)
          posters[project.clips[scene.mediaIndex + 1].id]!,
        if ((scene.kind == 'map' ||
                scene.kind == 'ending-map' ||
                scene.kind == 'back' ||
                followsMap) &&
            !orbit &&
            clip.streetview.mapPath != null)
          clip.streetview.mapPath!,
      };
      for (final asset in assets) {
        if (runner.cancelled) throw const FormatException('Export cancelled');
        await onPrecache(asset);
      }

      final animatedArrows =
          media && clip.streetview.showArrows && StreetviewMotion.active(clip);
      final expandDur = followsMap
          ? StreetviewTimeline.expandDuration(clip)
          : 0.0;

      Future<String> captureAt(String name, double capturePos) async {
        onCaptureSnapshot(false);
        onCapturePosition(capturePos);
        runner.seek(capturePos);
        final file = File('${temp.path}/$name.png');
        await file.writeAsBytes(await onCapturePng());
        return file.path;
      }

      final paths = <String>[];
      if (!orbit && media && !animatedArrows && !followsMap) {
        runner.updateProgress(.35 * i / scenes.length);
        runner.updateStatus(
          'Preparing journey scene ${i + 1} of ${scenes.length}…',
        );
        final settled = await captureAt('streetview-$i-0', scene.start);
        overlays.add(settled);
        frames.add(const []);
        overlayDurations.add(0.0);
      } else if (media && !animatedArrows && followsMap) {
        final count = (expandDur * M3Motion.exportFps).ceil();
        for (var f = 0; f < count; f++) {
          if (runner.cancelled) throw const FormatException('Export cancelled');
          runner.updateProgress(
            .35 * (i + f / max(1, count + 1)) / scenes.length,
          );
          runner.updateStatus(
            'Preparing journey scene ${i + 1} of ${scenes.length}…',
          );
          paths.add(
            await captureAt(
              'streetview-$i-$f',
              scene.start + f / M3Motion.exportFps,
            ),
          );
        }
        if (runner.cancelled) throw const FormatException('Export cancelled');
        final settled = await captureAt(
          'streetview-$i-settled',
          scene.start + min(scene.duration - .001, expandDur + .001),
        );
        overlays.add(settled);
        frames.add(paths);
        overlayDurations.add(expandDur);
      } else {
        final count = (scene.duration * M3Motion.exportFps).ceil();
        final cached = <String, String>{};
        for (var f = 0; f < count; f++) {
          if (runner.cancelled) throw const FormatException('Export cancelled');
          final key = StreetviewCapturePlan.key(project, scene, f);
          runner.updateProgress(.35 * (i + f / max(1, count)) / scenes.length);
          runner.updateStatus(
            'Preparing journey scene ${i + 1} of ${scenes.length}…',
          );
          final path = cached[key] ??= await captureAt(
            'streetview-$i-$f',
            scene.start + f / M3Motion.exportFps,
          );
          paths.add(path);
        }
        overlays.add(paths.last);
        frames.add(paths);
        overlayDurations.add(scene.duration);
      }

      clips.add(
        media
            ? {
                ...clip.toJson(),
                if (!orbit || !clip.isTimed)
                  'cameraFrames': StreetviewMotion.nativeFrames(clip),
                if (followsMap && expandDur > 0)
                  'containerExpand': {
                    'duration': expandDur,
                    'frames': StreetviewContainerMotion.nativeExpandFrames(
                      expandDur,
                    ),
                  },
                if (orbit && clip.isTimed)
                  'orbitPlaneFrames': [
                    for (int f = 0; f < paths.length; f++)
                      journey
                          .poseAt(
                            scene.mediaIndex,
                            'media',
                            (f / M3Motion.exportFps) / scene.duration,
                            approaching: true,
                          )
                          .native,
                  ],
              }
            : {
                ...clip.toJson(),
                'path': paths.first,
                'edits': <String, dynamic>{},
                'isVideo': false,
                'isGif': false,
                'duration': scene.duration,
                'trimStart': 0.0,
                'zoom': 1.0,
                'panX': 0.0,
                'keepAudio': false,
              },
      );
    }

    if (runner.cancelled) throw const FormatException('Export cancelled');

    runner.updatePhase(ExportPhase.encoding);
    runner.updateStatus('Encoding video…');
    runner.seek(0);
    onCapturePosition(null);

    workspace.watchProgress(renderer.progress, (v) {
      runner.updateProgress(.35 + .65 * v);
      runner.seek(project.duration * v);
    });

    final path = await renderer.exportFeed(
      template: project.template,
      clips: clips,
      overlays: overlays,
      frames: frames,
      transitions: List.filled(clips.length, 0),
      overlayDurations: overlayDurations,
      clipAudioVolume: project.clipAudioVolume,
      music: project.music,
    );

    if (runner.cancelled) throw const FormatException('Export cancelled');
    return path;
  }
}
