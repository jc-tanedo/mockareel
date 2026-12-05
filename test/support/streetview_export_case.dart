import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockareel/features/streetview_3d/data/orbit_scene_loader.dart';
import 'package:mockareel/features/streetview_3d/model/orbit_dolly.dart';
import 'package:mockareel/features/streetview_3d/model/orbit_media_pose.dart';
import 'package:mockareel/model/m3_motion.dart';
import 'package:mockareel/model/project.dart';
import 'package:mockareel/model/streetview_motion.dart';
import 'package:mockareel/pages/maps_editor_page.dart';
import 'package:mockareel/services/media_edits.dart';
import 'package:mockareel/services/native_renderer.dart';
import 'package:mockareel/services/project_store.dart';
import 'package:mockareel/widgets/reel_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'preview_video_platform.dart';

void testStreetviewExport(
  String transition, {
  bool smallImageCache = false,
  bool orbit = false,
  bool samePin = false,
}) {
  testWidgets(
    'Streetview $transition MP4 preserves media (small cache: $smallImageCache, same pin: $samePin)',
    (tester) async {
      final cache = PaintingBinding.instance.imageCache;
      final cacheLimit = cache.maximumSizeBytes;
      if (smallImageCache) cache.maximumSizeBytes = 1;
      addTearDown(() => cache.maximumSizeBytes = cacheLimit);
      final secondMediaIndex = transition == 'map' ? 4 : 3;
      final returnIndex = secondMediaIndex + 1;
      final endingMapIndex = returnIndex + 1;
      SharedPreferences.setMockInitialValues({});
      final previousVideoPlatform = VideoPlayerPlatform.instance;
      VideoPlayerPlatform.instance = PreviewVideoPlatform();
      addTearDown(() => VideoPlayerPlatform.instance = previousVideoPlatform);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      late Directory dir;
      late ProjectStore store;
      late ReelProject p;
      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp('streetview-export-');
        store = ProjectStore(root: dir);
        await store.initialize();
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawColor(const Color(0xff30ba80), BlendMode.src);
        final image = await recorder.endRecording().toImage(100, 100);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        final photo = File('${dir.path}/photo.png');
        await photo.writeAsBytes(png!.buffer.asUint8List());
        for (var i = 0; i < 2; i++) {
          await photo.copy('${dir.path}/source-$i.png');
        }
        final mapRecorder = ui.PictureRecorder();
        Canvas(mapRecorder).drawColor(const Color(0xff2040e0), BlendMode.src);
        final mapPicture = mapRecorder.endRecording();
        final mapImage = await mapPicture.toImage(100, 100);
        final mapPng = await mapImage.toByteData(
          format: ui.ImageByteFormat.png,
        );
        final mapPhoto = File('${dir.path}/map.png');
        await mapPhoto.writeAsBytes(mapPng!.buffer.asUint8List());
        mapImage.dispose();
        mapPicture.dispose();
        final mapAsset = orbit
            ? await File('${dir.path}/orbit.json').writeAsString(
                await rootBundle.loadString('assets/streetview3d/tokyo.json'),
              )
            : mapPhoto;
        final wallAsset = orbit
            ? await File('${dir.path}/wall.json').writeAsString(
                jsonEncode({
                  'credit': 'Wall fixture',
                  'grid': List.filled(625, 10),
                  'shapes': [
                    [
                      24,
                      [-25, -15, 5, -15, 5, 15, -25, 15],
                    ],
                  ],
                }),
              )
            : mapPhoto;
        p = ReelProject(
          template: orbit ? 'streetview-3d' : 'streetview',
          streetview: StreetviewSettings(
            openingMapSeconds: .5,
            laterMapSeconds: .5,
            endOnMap: true,
          ),
          clips: [
            for (var i = 0; i < 2; i++)
              ReelClip(
                id: '$i',
                path: '${dir.path}/source-$i.png',
                name: 'Media $i',
                isVideo: i == 1,
                sourceDuration: 3,
                duration: .5,
                streetview: StreetviewMedia(
                  place: PlaceDetails(
                    name: samePin ? 'Station' : 'Place $i',
                    address: samePin ? 'Shared pin' : 'Address $i',
                    latitude: 35.0,
                    longitude: samePin ? 139 : 139.0 + i * .002,
                  ),
                  mapPath: i == 1 || samePin ? wallAsset.path : mapAsset.path,
                  walkDepth: orbit && i == 0
                      ? List.generate(1024, (n) => n % 256)
                      : [],
                  walkMove: orbit && i == 0 ? 'right' : 'hold',
                  walkLayers: orbit && i == 0 ? List.filled(3, photo.path) : [],
                  panZoom: i == 1,
                  turntable: i == 1,
                  transition: transition,
                  transitionSeconds: .25,
                ),
              ),
          ],
        );
        if (orbit) {
          // Pin the composition for pixel assertions. The editor migration and
          // shuffle-order tests exercise random assignment separately.
          final firstScene = await OrbitSceneLoader.load(
            p.clips.first.streetview.mapPath!,
          );
          final lastScene = await OrbitSceneLoader.load(
            p.clips.last.streetview.mapPath!,
          );
          p.clips.first.streetview.wallId = firstScene.walls.keys.first;
          p.clips.last.streetview.wallId = lastScene.walls.keys.last;
          p.streetview.adoptClipLocations(p.clips);
          p.streetview.locations.last.overviewPath = mapPhoto.path;
        }
      });
      p.clips[1].edits = MediaEdits(
        fisheye: true,
        strength: .5,
        spots: [BlurSpot()],
      );
      final effectInputs = <Map>[];
      Map? request;
      final checks = <String, bool>{};
      Object? captureError;
      Future<List<int>> pixel(String path, int x, int y) async {
        final codec = await ui.instantiateImageCodec(
          await File(path).readAsBytes(),
        );
        try {
          final frame = await codec.getNextFrame();
          try {
            final bytes = await frame.image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            final offset = (y * frame.image.width + x) * 4;
            return bytes!.buffer.asUint8List(offset, 4).toList();
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }

      Future<int> alpha(String path, int x, int y) async =>
          (await pixel(path, x, y))[3];

      Future<bool> hasMedia(String path, {int x = 540, int y = 800}) async {
        final rgba = await pixel(path, x, y);
        // Both fixture clips are green; the opaque video placeholder is gray.
        return rgba[1] > rgba[0] + 30 && rgba[1] > rgba[2] + 30;
      }

      const progressChannel = MethodChannel('dev.mockareel/render-progress');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        progressChannel,
        (call) async => null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          progressChannel,
          null,
        ),
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        NativeRenderer.channel,
        (call) async {
          if (call.method == 'cancel') return null;
          if (call.method == 'thumbnail') {
            final path = (call.arguments as Map)['path'] as String;
            return path.contains('source-edits-v3') ? p.clips[1].path : path;
          }
          if (call.method == 'processMedia') {
            final args = call.arguments as Map;
            effectInputs.add(args);
            await File(args['output'] as String).writeAsBytes([1, 2, 3]);
            return args['output'];
          }
          if (call.method != 'export') {
            throw PlatformException(code: 'UNEXPECTED', message: call.method);
          }
          try {
            final args = call.arguments as Map;
            final frames = args['sceneFrames'] as List;
            final overlays = args['overlays'] as List;
            final clips = args['clips'] as List;
            checks['opening map animated'] = (frames[0] as List).length == 30;
            if (!orbit) {
              checks['opening map hold deduplicated'] =
                  (frames[0] as List).toSet().length < 30;
              checks['opening media expands from thumbnail'] =
                  (frames[1] as List).length == 14 &&
                  (clips[1]['containerExpand'] as Map)['duration'] == 0.225;
              checks['opening expand cutout transparent'] =
                  await alpha(frames[1][0] as String, 53 * 3, 511 * 3) == 0 &&
                  await alpha(frames[1][0] as String, 540, 800) == 255;
              checks['static media retains attribution'] =
                  await alpha(overlays[1] as String, 60, 100) > 0;
              checks['static media retains controls'] =
                  await alpha(overlays[1] as String, 975, 90) > 0;
              checks['static media retains place sheet'] =
                  await alpha(overlays[1] as String, 540, 1800) > 0;
            }
            if (orbit) {
              checks['photo camera is rendered every frame'] =
                  (frames[1] as List).length == 30 &&
                  await hasMedia(frames[1].last as String);
              final flight = frames[2] as List;
              int orbitDirFor(int index) => OrbitDolly.orbitDirectionFor(
                p.clips,
                index,
                (path) => path == null ? null : OrbitSceneLoader.cached(path),
              );
              if (transition == 'arrow') {
                Future<Offset> panelCenter(int i, double time) async {
                  final scene = await OrbitSceneLoader.load(
                    p.clips[i].streetview.mapPath!,
                  );
                  return MatrixUtils.transformPoint(
                        OrbitMediaPose.at(
                          'media',
                          time,
                          scene: scene,
                          wallId: p.clips[i].streetview.wallId,
                          closeApproach:
                              samePin && transition == 'arrow' && i == 1,
                          orbitDirection: orbitDirFor(i),
                        ).matrix,
                        const Offset(180, 320),
                      ) *
                      3;
                }

                final from = await panelCenter(0, 1),
                    to = await panelCenter(1, 0);
                final midChanged = samePin
                    ? !listEquals(
                        await File(flight.first).readAsBytes(),
                        await File(flight[flight.length ~/ 2]).readAsBytes(),
                      )
                    : !await hasMedia(
                        flight[flight.length - 3],
                        x: from.dx.round(),
                        y: from.dy.round(),
                      );
                checks['dolly leaves the outgoing panel and reaches the next panel'] =
                    await hasMedia(
                      flight.first,
                      x: from.dx.round(),
                      y: from.dy.round(),
                    ) &&
                    midChanged &&
                    (!samePin ||
                        p.clips.first.streetview.wallId !=
                            p.clips.last.streetview.wallId) &&
                    await hasMedia(
                      flight.last,
                      x: to.dx.round(),
                      y: to.dy.round(),
                    );
              }
              checks['opening thumbnail displays the first clip'] =
                  await hasMedia(frames[0].first, x: 150, y: 1490);
              for (final mapIndex in [
                if (transition == 'map') secondMediaIndex - 1,
                endingMapIndex,
              ]) {
                final color = await pixel(frames[mapIndex].first, 540, 800);
                checks['2D scene $mapIndex displays the destination map and thumbnail'] =
                    color[2] > color[1] + 50 &&
                    await hasMedia(frames[mapIndex].first, x: 150, y: 1490);
              }
              final videoFrames = frames[secondMediaIndex] as List;
              checks['video texture visible inside world panel'] =
                  await alpha(videoFrames.last, 540, 700) == 0;
              checks['world stays visible outside video panel'] =
                  await alpha(videoFrames.last, 150, 700) == 255;
              checks['photo occupies a bounded world surface'] =
                  !await hasMedia(frames[1].last, x: 150, y: 700);
              final wall = await OrbitSceneLoader.load(
                p.clips.last.streetview.mapPath!,
              );
              final returning = frames[returnIndex] as List;
              final lastReturn = OrbitMediaPose.at(
                'media',
                1,
                scene: wall,
                wallId: p.clips.last.streetview.wallId,
                orbitDirection: orbitDirFor(1),
              );
              final center =
                  MatrixUtils.transformPoint(
                    lastReturn.matrix,
                    const Offset(180, 320),
                  ) *
                  3;
              checks['back tap holds the final video frame on its wall'] =
                  await hasMedia(
                    returning.first,
                    x: center.dx.round(),
                    y: center.dy.round(),
                  ) &&
                  !await hasMedia(returning.first, x: 150, y: 700);
              for (final i in [if (transition == 'map') 2, returnIndex]) {
                final back = frames[i] as List;
                final middle = await File(back[back.length ~/ 2]).readAsBytes();
                final last = await File(back.last).readAsBytes();
                checks['return $i lifts into its destination without a cut'] =
                    !listEquals(await File(back.first).readAsBytes(), middle) &&
                    !listEquals(middle, last) &&
                    listEquals(
                      last,
                      await File(frames[i + 1].first).readAsBytes(),
                    );
              }
              final matrices =
                  args['clips'][secondMediaIndex]['orbitPlaneFrames'] as List;
              checks['native video uses the preview wall on every media frame'] =
                  wall.wallMount != null &&
                  matrices.length == videoFrames.length &&
                  List.generate(
                    matrices.length,
                    (f) => listEquals(
                      matrices[f] as List,
                      OrbitMediaPose.at(
                        'media',
                        f / M3Motion.exportFps / p.clips.last.duration,
                        scene: wall,
                        wallId: p.clips.last.streetview.wallId,
                        closeApproach: samePin && transition == 'arrow',
                        orbitDirection: orbitDirFor(1),
                      ).native,
                    ),
                  ).every((matches) => matches);
              final opening = frames[0] as List;
              final first = await File(opening.first).readAsBytes();
              final middle = await File(
                opening[opening.length * 2 ~/ 3],
              ).readAsBytes();
              final last = await File(opening.last).readAsBytes();
              checks['opening dives into the first photo without a cut'] =
                  !listEquals(first, middle) &&
                  !listEquals(middle, last) &&
                  listEquals(last, await File(frames[1].first).readAsBytes());
            } else {
              checks['active texture exposed'] =
                  await alpha(overlays[1] as String, 540, 800) == 0;
            }
            checks['movement composited'] =
                await alpha(frames[2][8] as String, 540, 800) == 255;
            for (final index in orbit ? <int>[] : [2, returnIndex]) {
              final sceneFrames = frames[index] as List;
              for (var frame = 0; frame < sceneFrames.length; frame++) {
                final back = index == returnIndex || transition == 'map';
                final elapsed = frame / M3Motion.exportFps;
                final duration =
                    p.clips[index == 2 ? 0 : 1].streetview.transitionSeconds;
                final rect = back
                    ? () {
                        final s = StreetviewContainerMotion.shrinkAt(
                          elapsed,
                          duration,
                        );
                        return Rect.fromLTWH(s.left, s.top, s.width, s.height);
                      }()
                    : const Rect.fromLTWH(0, 0, 360, 640);
                checks['scene $index frame $frame contains media'] =
                    await hasMedia(
                      sceneFrames[frame] as String,
                      x: (rect.center.dx * 3).round(),
                      y: (rect.center.dy * 3).round(),
                    );
              }
              if (index == returnIndex || transition == 'map') {
                final rgba = await pixel(sceneFrames.last as String, 540, 800);
                checks['scene $index shrinks media to reveal the map'] = orbit
                    ? rgba[3] == 255 &&
                          !await hasMedia(sceneFrames.last as String)
                    : rgba[2] > rgba[1] + 30 && rgba[2] > rgba[0] + 30;
              }
            }
            checks['ending map animated'] =
                (frames[endingMapIndex] as List).length == 30 &&
                (frames[endingMapIndex] as List).toSet().length == 1;
            checks['video retained'] =
                clips[secondMediaIndex]['isVideo'] == true;
            checks['edited source retained'] =
                (clips[secondMediaIndex]['path'] as String).contains(
                  'source-edits-v3',
                );
            checks['UI is never source-processed'] =
                effectInputs.length == 1 &&
                effectInputs.single['path'] == p.clips[1].path;
            final cameraFrames =
                clips[secondMediaIndex]['cameraFrames'] as List?;
            checks['camera plan retained'] =
                orbit ||
                (cameraFrames != null &&
                    cameraFrames.length > 9 &&
                    cameraFrames.first !=
                        cameraFrames[cameraFrames.length - 9]);
            checks['moving arrows captured'] =
                (frames[secondMediaIndex] as List).length == 30;
            checks['video blur ignored'] =
                ((effectInputs.single['edits'] as Map)['spots'] as List)
                    .isEmpty;
            checks['timeline duration'] =
                ((clips.fold<double>(
                          0,
                          (n, c) => n + (c['duration'] as num).toDouble(),
                        )) -
                        p.duration)
                    .abs() <
                .000001;
            request = args;
          } catch (e) {
            captureError = e;
            request = {};
          }
          throw PlatformException(
            code: 'TEST_COMPLETE',
            message: 'Captured native export request',
          );
        },
      );
      addTearDown(() async {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          NativeRenderer.channel,
          null,
        );
        await dir.delete(recursive: true);
      });
      await tester.runAsync(() async {
        // Complete the real file copy and edit debounce before widget pumping
        // switches to the fake clock. The encoder still consumes the same asset.
        await EditedMedia.instance.prepare(p.clips[1]);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: MapsEditorPage(store: store, initialProject: p),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      Future<void> settleMedia() async {
        // Edited media preparation includes real file I/O and a debounce timer.
        // Pumping only the fake clock can leave its spinner animating forever.
        // Wait for the actual player, yielding to real async work each time.
        for (var i = 0; i < 500; i++) {
          await tester.pump(const Duration(milliseconds: 30));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          if (find.byType(VideoPlayer).evaluate().length == 1 &&
              find.byType(CircularProgressIndicator).evaluate().isEmpty) {
            return;
          }
        }
        expect(
          find.byType(VideoPlayer),
          findsOneWidget,
          reason: 'The edited video must finish preparing before export',
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
      }

      if (orbit) {
        await tester.pump();
        await tester.tap(find.text('Clips').last);
        await tester.pump();
      }
      await settleMedia();
      await tester.tap(find.text('Export').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await settleMedia();
      expect(find.byType(TimelinePreview), findsOneWidget);
      await tester.tap(find.text('Export video'));
      await tester.pump();
      expect(
        find.byType(TimelinePreview),
        findsNothing,
        reason: 'Release preview video/audio players while encoding',
      );
      for (var i = 0; i < 1600 && request == null; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
      }
      expect(captureError, isNull);
      expect(
        request,
        isNotNull,
        reason: 'Export must reach the native encoder',
      );
      expect(request!['template'], orbit ? 'streetview-3d' : 'streetview');
      expect((request!['clips'] as List).length, endingMapIndex + 1);
      expect(checks.values, everyElement(true), reason: checks.toString());
      for (
        var i = 0;
        i < 100 && find.text('Cancel export').evaluate().isNotEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 16));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
      }
      await settleMedia();
      expect(find.text('Cancel export'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
