import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockareel/model/project.dart';
import 'package:mockareel/pages/feed_editor_page.dart';
import 'package:mockareel/theme/app_theme.dart';
import 'package:mockareel/widgets/reel_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../support/memory_project_store.dart';

void main() {
  testWidgets(
    'wide editor docks the timeline below the monitor and properties',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(1000, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final project = ReelProject(
        template: 'tiktok-feed',
        clips: [
          ReelClip(
            id: 'a',
            path: 'a.png',
            name: 'Cafe',
            isVideo: false,
            duration: 8,
          ),
        ],
      )..feed.opening = 'feed';
      await tester.pumpWidget(
        MaterialApp(
          home: FeedEditorPage(project: project, store: MemoryProjectStore()),
        ),
      );
      await tester.pumpAndSettle();

      final ruler = find.bySemanticsLabel('Timeline ruler');
      expect(tester.getSize(ruler).width, greaterThan(900));
      expect(tester.getSize(find.byType(ReelCanvas)).height, greaterThan(460));
      expect(find.bySemanticsLabel('Preview position'), findsNothing);
      expect(
        tester.getCenter(find.byTooltip('Play preview')).dy,
        tester.getCenter(find.byTooltip('Expand preview')).dy,
      );
      expect(
        tester.getTopLeft(ruler).dy,
        greaterThan(tester.getBottomLeft(find.text('Post duration')).dy),
      );
      await tester.tap(find.byTooltip('Play preview'));
      await tester.pump();
      await tester.tap(ruler);
      await tester.pumpAndSettle();
      final canvas = tester.widget<ReelCanvas>(find.byType(ReelCanvas));
      expect(canvas.position, closeTo(4, .1));
      expect(canvas.playing, isFalse);
      final timecode = find.text('00:00:04:00');
      expect(tester.getTopLeft(timecode).dx, lessThan(24));
      expect(find.text('240 · 60 fps'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('00:00:04:01'), findsOneWidget);

      await tester.tap(find.text('Audio'));
      await tester.pumpAndSettle();
      expect(ruler, findsOneWidget);
      await tester.tap(find.byTooltip('Cafe'));
      await tester.pumpAndSettle();
      expect(find.text('Post duration'), findsOneWidget);
      expect(find.bySemanticsLabel('Selected clip: Cafe'), findsOneWidget);

      final dockedHeight = tester.getSize(find.byType(ReelCanvas)).height;
      final dockedPosition = tester
          .widget<ReelCanvas>(find.byType(ReelCanvas))
          .position;
      await tester.tap(find.byTooltip('Expand preview'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(ReelCanvas)).height,
        greaterThan(dockedHeight),
      );
      expect(
        tester.widget<ReelCanvas>(find.byType(ReelCanvas)).position,
        dockedPosition,
      );
      expect(find.bySemanticsLabel('Preview position'), findsOneWidget);
      expect(ruler, findsNothing);
      expect(find.text('Post duration'), findsNothing);

      await tester.tap(find.byTooltip('Show editing controls'));
      await tester.pumpAndSettle();
      expect(ruler, findsOneWidget);
      expect(find.text('Post duration'), findsOneWidget);
    },
  );
  testWidgets('a new reel opens on Clips and exports from the app bar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final project = ReelProject(template: 'tiktok-feed');
    await tester.pumpWidget(
      MaterialApp(
        home: FeedEditorPage(project: project, store: MemoryProjectStore()),
      ),
    );
    expect(find.text('Add media'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(find.byTooltip('Save project'), findsNothing);
    expect(find.text('Scene'), findsOneWidget);
    expect(find.text('Audio'), findsOneWidget);
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    expect(find.text('Export video'), findsOneWidget);
    expect(find.text('Share project backup'), findsNothing);
  });

  testWidgets('phone editor tabs share a compact row above the inspector', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: FeedEditorPage(
          project: ReelProject(template: 'tiktok-feed'),
          store: MemoryProjectStore(),
        ),
      ),
    );

    final clips = find.text('Clips');
    final scene = find.text('Scene');
    final audio = find.text('Audio');
    final addMedia = find.text('Add media');
    expect(tester.getCenter(clips).dy, tester.getCenter(scene).dy);
    expect(tester.getCenter(scene).dy, tester.getCenter(audio).dy);
    expect(
      tester.getCenter(clips).dy - tester.getCenter(find.text('Preview')).dy,
      lessThan(290),
    );
    expect(
      tester.getTopLeft(addMedia).dy - tester.getBottomLeft(clips).dy,
      inInclusiveRange(0, 40),
    );

    await tester.tap(find.byTooltip('Expand preview'));
    await tester.pumpAndSettle();
    expect(clips, findsNothing);
    await tester.tap(find.byTooltip('Show editing controls'));
    await tester.pumpAndSettle();
    await tester.tap(audio);
    await tester.pumpAndSettle();
    expect(find.text('Add music'), findsOneWidget);
  });

  testWidgets('a phone keeps more space for clip properties while editing', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: FeedEditorPage(
          project: ReelProject(
            template: 'tiktok-feed',
            clips: [
              ReelClip(id: 'a', path: 'a.png', name: 'Cafe', isVideo: false),
            ],
          ),
          store: MemoryProjectStore(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byType(AppBar)).height, lessThanOrEqualTo(48));
    expect(tester.getSize(find.byType(ReelCanvas)).height, greaterThan(190));
    expect(tester.getTopLeft(find.text('Post duration')).dy, lessThan(525));
    expect(find.bySemanticsLabel('Timeline ruler'), findsOneWidget);
    expect(find.bySemanticsLabel('Preview position'), findsNothing);
  });

  testWidgets('edit and drag the selected post duration in seconds', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final clip = ReelClip(
      id: 'post',
      path: 'post.png',
      name: 'Post',
      isVideo: false,
      duration: 3.5,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: FeedEditorPage(
          project: ReelProject(template: 'tiktok-feed', clips: [clip]),
          store: MemoryProjectStore(),
        ),
      ),
    );

    final control = find.byTooltip('Edit Post duration');
    final border = find.descendant(
      of: control,
      matching: find.byWidgetPredicate(
        (widget) => widget is Ink && widget.decoration is ShapeDecoration,
      ),
    );
    final ink = tester.widget<Ink>(border).decoration! as ShapeDecoration;
    final outline = ink.shape as OutlineInputBorder;
    expect(outline.borderRadius, BorderRadius.zero);
    expect(outline.borderSide.width, 1);
    expect(tester.getSize(border).height, lessThanOrEqualTo(36));
    expect(tester.getSize(control).height, greaterThanOrEqualTo(48));
    final value = tester.widget<Text>(
      find.descendant(of: control, matching: find.text('3.5s')),
    );
    expect(
      value.style?.color,
      Theme.of(tester.element(control)).colorScheme.primary,
    );

    await tester.tap(control);
    await tester.pumpAndSettle();
    final entry = find.widgetWithText(TextFormField, 'Post duration');
    final decorator = tester.widget<InputDecorator>(
      find.descendant(of: entry, matching: find.byType(InputDecorator)),
    );
    expect(
      (decorator.decoration.focusedBorder! as OutlineInputBorder).borderRadius,
      BorderRadius.zero,
    );
    await tester.enterText(entry, '2.7');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(clip.duration, 2.7);

    await tester.drag(
      find.byTooltip('Edit Post duration'),
      const Offset(45, 0),
    );
    await tester.pumpAndSettle();
    expect(clip.duration, greaterThan(2.7));

    expect(find.text('Zoom'), findsNothing);
    await tester.tap(find.text('Framing'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit Zoom').hitTestable(), findsOneWidget);
  });

  testWidgets('dragging a thumbnail handle reorders and selects that post', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final first = ReelClip(
      id: 'first',
      path: 'first.png',
      name: 'First',
      isVideo: false,
      duration: 2,
    );
    final second = ReelClip(
      id: 'second',
      path: 'second.png',
      name: 'Second',
      isVideo: false,
      duration: 3,
    );
    final project = ReelProject(
      template: 'tiktok-feed',
      clips: [first, second],
    );
    final store = MemoryProjectStore();
    await tester.pumpWidget(
      MaterialApp(
        home: FeedEditorPage(project: project, store: store),
      ),
    );

    final handle = find.byTooltip('Reorder Second');
    final firstTarget = find.byTooltip('First');
    final secondTarget = find.byTooltip('Second');
    expect(
      tester.getSize(secondTarget).width,
      greaterThan(tester.getSize(firstTarget).width),
    );
    final shift =
        tester.getCenter(firstTarget).dx - tester.getTopLeft(secondTarget).dx;
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump();
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump();
    await gesture.moveBy(Offset(shift + 30, 0));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(project.clips, [second, first]);
    await tester.tap(find.byTooltip('Edit Post duration'));
    await tester.pumpAndSettle();
    final entry = find.widgetWithText(TextFormField, 'Post duration');
    expect(tester.widget<TextFormField>(entry).initialValue, '3.0');
  });

  testWidgets('home settings only appear when the reel uses the home screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final project = ReelProject(template: 'tiktok-feed')..feed.opening = 'feed';
    await tester.pumpWidget(
      MaterialApp(
        home: FeedEditorPage(project: project, store: MemoryProjectStore()),
      ),
    );
    await tester.tap(find.text('Scene'));
    await tester.pumpAndSettle();
    expect(find.text('Home screen & status bar'), findsNothing);
    await tester.tap(find.text('Home screen'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Home screen & status bar'), 180);
    expect(find.text('Home screen OS'), findsNothing);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home screen & status bar'));
    await tester.pumpAndSettle();
    expect(find.text('Home screen OS'), findsOneWidget);
  });

  testWidgets('Feed scene duration accepts hundredths of a second', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final project = ReelProject(template: 'tiktok-feed')..feed.opening = 'feed';
    await tester.pumpWidget(
      MaterialApp(
        home: FeedEditorPage(project: project, store: MemoryProjectStore()),
      ),
    );
    await tester.tap(find.text('Scene'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit Swipe duration'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Swipe duration'),
      '0.37',
    );
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(project.slideSeconds, .37);
    expect(find.text('0.37s'), findsOneWidget);
  });
}
