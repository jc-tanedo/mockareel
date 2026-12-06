import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockareel/model/project.dart';
import 'package:mockareel/pages/exported_video_page.dart';
import 'package:mockareel/pages/template_picker_page.dart';
import 'package:mockareel/services/native_renderer.dart';
import 'package:mockareel/theme/app_theme.dart';
import 'package:mockareel/widgets/editor_section_card.dart';
import 'package:mockareel/widgets/export_monitor.dart';
import 'package:mockareel/widgets/feed_export_panel.dart';
import 'package:mockareel/widgets/m3_wavy_progress.dart';
import 'package:mockareel/widgets/reel_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('TemplatePickerPage uses Adobe preset grid and sharp tiles', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() => tester.binding.setSurfaceSize(null));

    String? chosen;
    for (final size in [
      const Size(390, 844),
      const Size(320, 568),
      const Size(1024, 768),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(size),
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    chosen = await Navigator.of(context).push<String>(
                      MaterialPageRoute(
                        builder: (_) => const TemplatePickerPage(),
                      ),
                    );
                  },
                  child: const Text('Pick'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(AppBar)).height, lessThanOrEqualTo(48));
      expect(find.text('Choose a template'), findsOneWidget);
      expect(find.text('PRESETS'), findsOneWidget);
      expect(find.text('Templates'), findsOneWidget);
      expect(find.text('1080 × 1920 · 60 fps'), findsOneWidget);
      expect(find.text('Maps place story'), findsOneWidget);
      expect(find.text('TikTok FYP scroll'), findsOneWidget);
      expect(find.text('Streetview 3D'), findsOneWidget);
      expect(find.text('Streetview journey'), findsOneWidget);
      expect(find.byType(Card), findsNothing);
      if (size.width == 390) {
        final grid = tester.widget<GridView>(find.byType(GridView));
        expect(grid.padding, EdgeInsets.zero);
        final delegate =
            grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
        expect(delegate.crossAxisSpacing, lessThanOrEqualTo(1));
        expect(delegate.mainAxisSpacing, lessThanOrEqualTo(1));
      }
      expect(tester.takeException(), isNull, reason: '$size');
    }

    await tester.tap(find.text('TikTok FYP scroll'));
    await tester.pumpAndSettle();
    expect(chosen, 'tiktok-feed');
  });

  testWidgets(
    'EditorExportPanel uses Adobe render settings sheet and disclosure',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final project = ReelProject(
        headerMode: 'photo',
        clips: [
          ReelClip(
            id: 'c1',
            path: 'missing.jpg',
            name: 'Photo',
            isVideo: false,
            duration: 9.5,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showEditorExportSheet(
                    context,
                    project: project,
                    busy: false,
                    onExport: () {},
                    onExportPng: (_) {},
                  ),
                  child: const Text('Open export'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open export'));
      await tester.pumpAndSettle();

      expect(find.text('RENDER SETTINGS'), findsOneWidget);
      expect(find.text('H.264 · MP4'), findsOneWidget);
      expect(find.text('1080 × 1920 (9:16)'), findsOneWidget);
      expect(find.text('60 fps'), findsOneWidget);
      expect(find.text('9.5 s'), findsOneWidget);
      final exportButton = find.widgetWithText(FilledButton, 'Export video');
      expect(exportButton, findsOneWidget);
      expect(tester.getSize(exportButton).width, 390);

      final disclosure = find.ancestor(
        of: find.text('More formats'),
        matching: find.byType(EditorDisclosure),
      );
      expect(disclosure, findsOneWidget);
      expect(
        find.descendant(
          of: disclosure,
          matching: find.byIcon(Icons.arrow_right),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('More formats'));
      await tester.pumpAndSettle();
      expect(find.text('Transparent template PNG'), findsOneWidget);
      expect(find.text('Full snapshot PNG'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ExportMonitor uses Adobe render queue styling without wavy bar',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final size in [
        const Size(390, 844),
        const Size(320, 568),
        const Size(1024, 768),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            home: ExportMonitor(
              title: 'Weekend Coffee Walk',
              status: 'Encoding video frames…',
              phase: ExportPhase.encoding,
              progress: 0.64,
              position: 6.1,
              duration: 9.5,
              preview: const ColoredBox(color: Colors.black),
              onCancel: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final headerFinder = find.byKey(
          const ValueKey('export-monitor-header'),
        );
        expect(headerFinder, findsOneWidget);
        expect(tester.getSize(headerFinder).height, lessThanOrEqualTo(48));

        final jobBadgeContainer = find
            .ancestor(
              of: find.text('1 JOB'),
              matching: find.byWidgetPredicate(
                (w) => w is Container && w.decoration is BoxDecoration,
              ),
            )
            .first;
        final badgeDecoration =
            tester.widget<Container>(jobBadgeContainer).decoration!
                as BoxDecoration;
        expect(
          badgeDecoration.borderRadius == null ||
              badgeDecoration.borderRadius == BorderRadius.zero,
          isTrue,
        );

        expect(find.byType(M3WavyProgressBar), findsNothing);
        expect(find.text('Prepare'), findsOneWidget);
        expect(find.text('Encode'), findsOneWidget);
        expect(find.text('Finish'), findsOneWidget);
        expect(find.text('64%'), findsOneWidget);
        expect(find.text('SCENE PREVIEW · 0:06 / 0:09'), findsOneWidget);
        expect(find.text('Cancel export'), findsOneWidget);
        if (size.width == 390) {
          expect(
            tester
                .getSize(find.byKey(const ValueKey('export-monitor-job-panel')))
                .width,
            390,
          );
        }
        expect(tester.takeException(), isNull, reason: '$size');
      }

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('TimelinePreview monitor frame uses sharp 0px corners', (
    tester,
  ) async {
    final project = ReelProject(
      clips: [ReelClip(id: 'a', path: 'a.jpg', name: 'Clip A', isVideo: false)],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: TimelinePreview(project: project)),
      ),
    );
    await tester.pump();

    expect(
      find.ancestor(
        of: find.byType(ReelCanvas),
        matching: find.byType(ClipRRect),
      ),
      findsNothing,
    );
    expect(
      find.ancestor(
        of: find.byType(ReelCanvas),
        matching: find.byType(ClipRect),
      ),
      findsOneWidget,
    );
  });

  testWidgets('ExportedVideoPage uses Adobe output header and docked actions', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final size in [
      const Size(390, 844),
      const Size(320, 568),
      const Size(1024, 768),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(size),
          theme: buildAppTheme(),
          home: ExportedVideoPage(
            path: '/nonexistent/reel.mp4',
            renderer: NativeRenderer(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(AppBar)).height, lessThanOrEqualTo(48));
      expect(find.text('Your reel is ready'), findsOneWidget);
      expect(find.text('OUTPUT'), findsOneWidget);
      expect(find.text('Share video'), findsOneWidget);
      expect(find.text('Save to gallery'), findsOneWidget);
      if (size.width == 390) {
        expect(
          tester
              .getSize(find.widgetWithText(FilledButton, 'Share video'))
              .width,
          390,
        );
      }
      expect(find.byType(Card), findsNothing);
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });
}
