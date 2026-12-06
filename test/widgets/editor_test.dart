import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockareel/app.dart';
import 'package:mockareel/model/project.dart';
import 'package:mockareel/pages/maps_editor_page.dart';
import 'package:mockareel/widgets/creation_steps.dart';
import 'package:mockareel/widgets/reel_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../support/memory_project_store.dart';

void main() {
  late MemoryProjectStore store;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store = MemoryProjectStore();
  });
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MockareelApp(store: store, editorProject: await store.restore()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('real editor and export empty state fit a narrow phone', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Add media'), findsOneWidget);
    for (final tab in ['Clips', 'Audio', 'Scene']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$tab layout');
    }
    await tester.tap(find.text('Export').last);
    await tester.pumpAndSettle();
    final renderButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Export video'),
    );
    expect(renderButton.onPressed, isNull);
    expect(find.textContaining('Add at least one clip'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'output theme toggles and saves independently of the editor theme',
    (tester) async {
      await open(tester);
      expect((await store.restore()).darkOutput, false);
      await tester.tap(find.text('Scene'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Look'),
        190,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('place-inspector-0')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Look'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Dark output'));
      await tester.tap(find.byTooltip('Dark output'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect((await store.restore()).darkOutput, true);
      expect(
        Theme.of(tester.element(find.byType(MapsEditorPage))).brightness,
        Brightness.dark,
      );
      await tester.pumpWidget(const SizedBox());
      await open(tester);
      await tester.tap(find.text('Scene'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Look'),
        190,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('place-inspector-0')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Look'));
      await tester.pumpAndSettle();
      final picker = tester.widget<SegmentedButton<bool>>(
        find.byType(SegmentedButton<bool>),
      );
      expect(picker.selected, {true});
      await tester.ensureVisible(find.byTooltip('Light output'));
      await tester.tap(find.byTooltip('Light output'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect((await store.restore()).darkOutput, false);
      expect(
        Theme.of(tester.element(find.byType(MapsEditorPage))).brightness,
        Brightness.dark,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('a project reopens in its last section', (tester) async {
    await store.save(ReelProject());
    await open(tester);
    await tester.tap(find.text('Audio'));
    await tester.pumpAndSettle();
    expect(find.text('Add music'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(find.text('Add music'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'preview stays pinned while the inspector scrolls and expands on demand',
    (tester) async {
      await open(tester);
      await tester.tap(find.text('Scene'));
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byType(TimelinePreview));
      await tester.drag(
        find.byKey(const ValueKey('place-inspector-0')),
        const Offset(0, -170),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(TimelinePreview)), rect);
      await tester.tap(find.byTooltip('Expand preview'));
      await tester.pumpAndSettle();
      expect(find.text('Place details'), findsNothing);
      expect(
        tester.getSize(find.byType(TimelinePreview)).height,
        greaterThan(rect.height),
      );
      await tester.tap(find.byTooltip('Show editing controls'));
      await tester.pumpAndSettle();
      expect(find.text('Text overlays'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('controls fit a short phone and landscape with real clips', (
    tester,
  ) async {
    await store.save(
      ReelProject(
        clips: [
          ReelClip(
            id: 'one',
            path: '/missing.jpg',
            name: 'A very long media filename.jpg',
            isVideo: false,
          ),
        ],
      ),
    );
    await open(tester);
    for (final size in [const Size(320, 568), const Size(844, 390)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      for (final step in ['Clips', 'Audio', 'Scene']) {
        await tester.tap(find.text(step).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size $step');
      }
    }
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'keyboard gives the inspector space while preserving the focused field',
    (tester) async {
      await open(tester);
      await tester.tap(find.text('Scene'));
      await tester.pumpAndSettle();
      final field = find.widgetWithText(TextField, 'Place name');
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(find.byType(EditorNavigation), findsNothing);
      expect(find.byType(TimelinePreview), findsNothing);
      await tester.enterText(field, 'Keyboard edit');
      tester.view.resetViewInsets();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(find.byType(EditorNavigation), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect((await store.restore()).place.name, 'Keyboard edit');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('edited place persists and restores with the project', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Scene'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, 'Place name');
    await tester.ensureVisible(field);
    await tester.enterText(field, 'Weekend cafe');
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect((await store.restore()).place.name, 'Weekend cafe');
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'Place name'))
          .controller!
          .text,
      'Weekend cafe',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('timeline uses real clip count and independent timing', (
    tester,
  ) async {
    final p = ReelProject(
      clips: List.generate(
        7,
        (i) => ReelClip(
          id: '$i',
          path: '/missing/$i.jpg',
          name: 'Photo $i',
          isVideo: false,
          duration: i + 1,
        ),
      ),
    );
    await store.save(p);
    await open(tester);
    await tester.tap(find.text('Clips').last);
    await tester.pumpAndSettle();
    expect(find.text('7 clips · 28.0 seconds'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Remove clip'),
      150,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.tap(find.text('Remove clip'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byWidgetPredicate(
        (w) => w is ListView && w.scrollDirection == Axis.vertical,
      ),
      const Offset(0, 800),
    );
    await tester.pumpAndSettle();
    expect(find.text('6 clips · 27.0 seconds'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect((await store.restore()).clips.first.name, 'Photo 1');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('select a Maps clip and move it earlier from the clip menu', (
    tester,
  ) async {
    await store.save(
      ReelProject(
        clips: [
          ReelClip(id: 'a', path: 'a.jpg', name: 'Cafe', isVideo: false),
          ReelClip(id: 'b', path: 'b.jpg', name: 'Menu board', isVideo: false),
        ],
      ),
    );
    await open(tester);
    await tester.tap(find.byTooltip('Menu board'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Clip order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move earlier'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 800));
    expect((await store.restore()).clips.map((clip) => clip.id), ['b', 'a']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Maps shows common properties and reveals framing on demand', (
    tester,
  ) async {
    await store.save(
      ReelProject(
        clips: [ReelClip(id: 'a', path: 'a.jpg', name: 'Cafe', isVideo: false)],
      ),
    );
    await open(tester);
    expect(find.byTooltip('Edit Duration').hitTestable(), findsOneWidget);
    expect(find.text('Caption (optional)'), findsOneWidget);
    expect(find.text('Card width'), findsNothing);
    final framing = find.text('Framing');
    await tester.ensureVisible(framing);
    final disclosure = find.ancestor(
      of: framing,
      matching: find.byType(ExpansionTile),
    );
    final arrow = find.descendant(
      of: disclosure,
      matching: find.byIcon(Icons.arrow_right),
    );
    expect(tester.getCenter(arrow).dx, lessThan(tester.getTopLeft(framing).dx));
    await tester.tap(framing);
    await tester.pumpAndSettle();
    final width = find.byTooltip('Edit Card width');
    await tester.ensureVisible(width);
    final zoom = find.byTooltip('Edit Zoom');
    expect(tester.getTopLeft(width).dx, tester.getTopLeft(zoom).dx);
    expect(
      tester.getTopLeft(width).dx,
      closeTo(tester.getTopLeft(find.byTooltip('Edit Duration')).dx, 1),
    );
    expect(tester.getTopRight(width).dx, lessThan(330));
    await tester.tap(width);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Card width'),
      '246',
    );
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 800));
    expect((await store.restore()).clips.single.cardWidth, .75);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Street View timeline includes the opening map before its clip', (
    tester,
  ) async {
    final project = ReelProject(
      template: 'streetview',
      clips: [
        ReelClip(
          id: 'a',
          path: 'a.jpg',
          name: 'Cafe clip',
          isVideo: false,
          duration: 3,
        ),
      ],
    );
    project.streetview.openingMapSeconds = 2;
    project.streetview.endOnMap = false;
    await store.save(project);
    await open(tester);
    final ruler = tester.getRect(find.bySemanticsLabel('Timeline ruler'));
    final clip = tester.getRect(find.byTooltip('Cafe clip'));
    expect(clip.left, closeTo(ruler.left + ruler.width * .4, 1));
    expect(ruler.bottom, lessThan(tester.getTopLeft(find.text('Clips')).dy));
    await tester.tapAt(Offset(ruler.left + ruler.width * .2, ruler.center.dy));
    await tester.pumpAndSettle();
    final canvas = find.descendant(
      of: find.byType(TimelinePreview),
      matching: find.byType(ReelCanvas),
    );
    expect(tester.widget<ReelCanvas>(canvas).position, closeTo(1, .02));
  });

  testWidgets('caption uses a compact square field with a visible focus edge', (
    tester,
  ) async {
    await store.save(
      ReelProject(
        clips: [ReelClip(id: 'a', path: 'a.jpg', name: 'Cafe', isVideo: false)],
      ),
    );
    await open(tester);
    final caption = find.widgetWithText(TextFormField, 'Caption (optional)');
    final decorator = find.descendant(
      of: caption,
      matching: find.byType(InputDecorator),
    );
    final decoration = tester.widget<InputDecorator>(decorator).decoration;
    final idle = decoration.enabledBorder! as OutlineInputBorder;
    final focused = decoration.focusedBorder! as OutlineInputBorder;
    final colors = Theme.of(tester.element(caption)).colorScheme;
    expect(tester.getSize(caption).height, lessThanOrEqualTo(44));
    expect(idle.borderRadius, BorderRadius.zero);
    expect(idle.borderSide, BorderSide(color: colors.outline));
    expect(focused.borderRadius, BorderRadius.zero);
    expect(focused.borderSide.color, colors.primary);
    await tester.tap(caption);
    await tester.pumpAndSettle();
    expect(tester.widget<InputDecorator>(decorator).isFocused, isTrue);
  });

  testWidgets('Maps reel motion can be edited in Scene before adding clips', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Motion'), findsNothing);
    await tester.tap(find.text('Scene'));
    await tester.pumpAndSettle();
    final motion = find.text('Motion');
    await tester.scrollUntilVisible(
      motion,
      120,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('place-inspector-0')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Slide speed'), findsNothing);
    await tester.tap(motion);
    await tester.pumpAndSettle();
    final slide = find.byTooltip('Edit Slide speed');
    await tester.ensureVisible(slide);
    await tester.tap(slide);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Slide speed'),
      '0.5',
    );
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 800));
    expect((await store.restore()).slideSeconds, .5);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the Maps header accepts an exact zoom level in API mode', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'mapsApiKey': 'test-key',
      'mapsUseApiHeaders': true,
    });
    await store.save(ReelProject(headerMode: 'map'));
    await open(tester);
    await tester.tap(find.text('Scene'));
    await tester.pumpAndSettle();
    final zoom = find.byTooltip('Edit Map zoom');
    await tester.scrollUntilVisible(
      zoom,
      150,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('place-inspector-0')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(zoom);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Map zoom'),
      '18',
    );
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 800));
    expect((await store.restore()).mapZoom, 18);
    await tester.pumpWidget(const SizedBox());
  });
}
