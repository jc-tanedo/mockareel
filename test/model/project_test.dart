import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockareel/model/feed.dart';
import 'package:mockareel/model/project.dart';
import 'package:mockareel/services/project_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Feed project timing includes the search intro and home outro', () {
    final project = ReelProject(
      template: 'tiktok-feed',
      feed: FeedSettings(
        search: 'Coffee',
        typingSeconds: 1.5,
        loadingSeconds: .5,
        homeSeconds: 1,
        closeToHome: true,
      ),
      clips: [
        for (final duration in [1.0, 2.0])
          ReelClip(
            id: '$duration',
            path: 'coffee.jpg',
            name: 'Coffee',
            isVideo: false,
            duration: duration,
          ),
      ],
    );

    expect(project.startOf(0), 2);
    expect(project.startOf(1), 3);
    expect(project.clipAt(2.99), 0);
    expect(project.clipAt(3), 1);
    expect(project.clipAt(5), 1);
    expect(project.duration, closeTo(6.45, .000001));
  });
  test('trim and duration stay within a video, including subsecond clips', () {
    final clip = ReelClip(
      id: 'x',
      path: 'x.mp4',
      name: 'x',
      isVideo: true,
      sourceDuration: 2,
      duration: 9,
      trimStart: 12,
    );
    expect(clip.duration, 2);
    expect(clip.trimStart, 0);
    clip.duration = .5;
    clip.trimStart = 12;
    clip.normalize();
    expect(clip.trimStart, 1.5);
    final short = ReelClip(
      id: 'y',
      path: 'y',
      name: 'y',
      isVideo: true,
      sourceDuration: .2,
    );
    expect(short.duration, .2);
  });
  test('timeline switches at exact scene boundaries and clamps at the end', () {
    final p = ReelProject(
      clips: [
        for (final d in [1.0, 2.0, 3.0])
          ReelClip(id: '$d', path: 'x', name: 'x', isVideo: false, duration: d),
      ],
    );
    expect(p.clipAt(.99), 0);
    expect(p.clipAt(1), 1);
    expect(p.clipAt(3), 2);
    expect(p.clipAt(6), 2);
    expect(p.startOf(2), 3);
  });
  test(
    'owned media and portable project survive removal of original picker file',
    () async {
      SharedPreferences.setMockInitialValues({});
      final root = await Directory.systemTemp.createTemp('mockareel-storage-');
      addTearDown(() => root.delete(recursive: true));
      final store = ProjectStore(root: Directory('${root.path}/first'));
      await store.initialize();
      final source = File('${root.path}/picker.jpg');
      await source.writeAsBytes([1, 2, 3, 4]);
      final retained = await store.retainMedia(source.path, 'picker.jpg');
      await source.delete();
      final p = ReelProject(
        title: 'Cafe reel',
        darkOutput: true,
        headerMode: 'photo',
        sheetIntroSeconds: 0,
        heroClipId: 'clip',
        storyBadge: 'weekend find',
        storyChrome: true,
        slideSeconds: .3,
        place: PlaceDetails(name: 'My cafe', address: 'Makati'),
        clips: [
          ReelClip(
            id: 'clip',
            path: retained,
            name: 'picker.jpg',
            isVideo: false,
            duration: 4,
            caption: 'A great discovery',
            cardWidth: .6,
            cardHeight: .8,
            zoom: 1.4,
            panX: -.4,
          ),
        ],
      );
      await store.save(p);
      expect(
        await File((await store.restore()).clips.single.path).readAsBytes(),
        [1, 2, 3, 4],
      );
      final backup = await store.backup(p);
      final second = ProjectStore(root: Directory('${root.path}/second'));
      await second.initialize();
      final imported = await second.importBackup(backup);
      await Directory('${root.path}/first/media').delete(recursive: true);
      expect(imported.id, isNot(p.id));
      expect(imported.place.name, 'My cafe');
      expect(imported.darkOutput, true);
      expect(imported.heroClipId, imported.clips.single.id);
      expect(imported.storyBadge, 'weekend find');
      expect(imported.storyChrome, true);
      expect(imported.storyChromeClose, true);
      expect(imported.storyChromeText, true);
      expect(imported.storyChromeStickers, true);
      expect(imported.storyChromeMusic, true);
      expect(imported.storyChromeEffects, true);
      expect(imported.storyChromeLike, true);
      expect(imported.slideSeconds, .3);
      expect(imported.clips.single.cardWidth, .6);
      expect(imported.clips.single.cardHeight, .8);
      expect(imported.clips.single.zoom, 1.4);
      expect(imported.clips.single.panX, -.4);
      expect(imported.clips.single.caption, 'A great discovery');
      expect(imported.clips.single.duration, 4);
      expect(await File(imported.clips.single.path).readAsBytes(), [
        1,
        2,
        3,
        4,
      ]);
      expect((await second.restore()).title, 'Cafe reel');
    },
  );
}
