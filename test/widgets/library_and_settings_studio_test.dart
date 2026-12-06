import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockareel/model/project.dart';
import 'package:mockareel/pages/feed_editor_page.dart';
import 'package:mockareel/pages/library_page.dart';
import 'package:mockareel/pages/maps_editor_page.dart';
import 'package:mockareel/pages/settings_page.dart';
import 'package:mockareel/theme/app_theme.dart';
import 'package:mockareel/widgets/maps_key_dialog.dart';
import 'package:mockareel/widgets/studio_chrome.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/memory_project_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void expectAchromatic(Color color, String label) {
    expect(
      (color.r - color.g).abs(),
      lessThan(1e-6),
      reason: '$label must be neutral gray (r == g)',
    );
    expect(
      (color.g - color.b).abs(),
      lessThan(1e-6),
      reason: '$label must be neutral gray (g == b)',
    );
  }

  void expectZeroRadius(Object? shape, String label) {
    expect(shape, isA<RoundedRectangleBorder>(), reason: label);
    expect(
      (shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.zero,
      reason: '$label must use sharp BorderRadius.zero corners',
    );
  }

  Future<MemoryProjectStore> buildSampleStore() async {
    final store = MemoryProjectStore();
    await store.save(
      ReelProject(
        id: 'p-maps',
        title: 'Cafe Walk',
        template: 'maps-place',
        updatedAt: DateTime(2026, 12, 6, 10, 0),
        clips: [
          ReelClip(
            id: 'c1',
            path: 'missing-1.jpg',
            name: 'Espresso',
            isVideo: false,
            duration: 9.5,
          ),
        ],
      ),
    );
    await store.save(
      ReelProject(
        id: 'p-feed',
        title: 'Alpha Feed',
        template: 'tiktok-feed',
        updatedAt: DateTime(2026, 12, 5, 14, 0),
        clips: [
          ReelClip(
            id: 'c2',
            path: 'missing-2.jpg',
            name: 'Slide 1',
            isVideo: false,
            duration: 3.0,
          ),
          ReelClip(
            id: 'c3',
            path: 'missing-3.jpg',
            name: 'Slide 2',
            isVideo: false,
            duration: 3.0,
          ),
        ],
      ),
    );
    await store.save(
      ReelProject(
        id: 'p-sv',
        title: 'Harbor Orbit',
        template: 'streetview-3d',
        updatedAt: DateTime(2026, 12, 4, 9, 0),
        clips: [
          ReelClip(
            id: 'c4',
            path: 'missing-4.jpg',
            name: 'Pier',
            isVideo: false,
            duration: 4.0,
          ),
        ],
      ),
    );
    return store;
  }

  test(
    'buildAppTheme uses neutral charcoal surfaces and sharp Adobe shapes',
    () {
      final theme = buildAppTheme();
      final colors = theme.colorScheme;

      expectAchromatic(colors.surface, 'surface');
      expectAchromatic(colors.surfaceContainerLowest, 'surfaceContainerLowest');
      expectAchromatic(colors.surfaceContainerLow, 'surfaceContainerLow');
      expectAchromatic(colors.surfaceContainer, 'surfaceContainer');
      expectAchromatic(colors.surfaceContainerHigh, 'surfaceContainerHigh');
      expect((colors.surface.r * 255).round(), lessThanOrEqualTo(0x14));
      expect(
        (colors.surfaceContainerLowest.r * 255).round(),
        lessThanOrEqualTo(0x0c),
      );
      expect(
        (colors.surfaceContainerLow.r * 255).round(),
        lessThanOrEqualTo(0x1a),
      );

      for (final gradient in [
        StudioGradients.bar(colors),
        StudioGradients.panel(colors),
        StudioGradients.well(colors),
      ]) {
        expect(gradient.begin, Alignment.topCenter);
        expect(gradient.end, Alignment.bottomCenter);
        expect(
          gradient.colors.first.computeLuminance(),
          greaterThan(gradient.colors.last.computeLuminance()),
        );
      }

      expect(theme.appBarTheme.toolbarHeight, lessThanOrEqualTo(48));
      expectZeroRadius(theme.cardTheme.shape, 'cardTheme');
      expectZeroRadius(theme.dialogTheme.shape, 'dialogTheme');
      expectZeroRadius(theme.popupMenuTheme.shape, 'popupMenuTheme');
      expectZeroRadius(
        theme.filledButtonTheme.style?.shape?.resolve({}),
        'filledButtonTheme',
      );
      expectZeroRadius(
        theme.outlinedButtonTheme.style?.shape?.resolve({}),
        'outlinedButtonTheme',
      );
      expectZeroRadius(
        theme.textButtonTheme.style?.shape?.resolve({}),
        'textButtonTheme',
      );
      expectZeroRadius(
        theme.segmentedButtonTheme.style?.shape?.resolve({}),
        'segmentedButtonTheme',
      );
    },
  );

  testWidgets('LibraryPage wide displays Adobe Home sidebar and controls', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1024, 768));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = await buildSampleStore();

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: LibraryPage(store: store),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byType(AppBar)).height, lessThanOrEqualTo(48));
    expect(find.text('Mr'), findsNothing);
    expect(find.byType(StudioAppBadge), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('New project'), findsOneWidget);
    expect(find.text('Open backup'), findsOneWidget);
    expect(find.byTooltip('Import project backup'), findsOneWidget);
    expect(find.byKey(const ValueKey('library-filter-all')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('library-filter-maps-place')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('library-filter-tiktok-feed')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('library-filter-streetview')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('library-filter-streetview-3d')),
      findsOneWidget,
    );
    expect(find.text('Your projects'), findsOneWidget);
    expect(find.byTooltip('Grid view'), findsOneWidget);
    expect(find.byTooltip('List view'), findsOneWidget);
    expect(find.byTooltip('Sort projects'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Filter projects'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LibraryPage narrow sizes fit cleanly with sharp tiles', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = await buildSampleStore();

    for (final size in [const Size(390, 844), const Size(320, 568)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: LibraryPage(store: store),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('New project'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.byTooltip('Import project backup'), findsOneWidget);

      if (size.width == 390) {
        expect(
          tester
              .getTopLeft(find.widgetWithText(FilledButton, 'New project'))
              .dx,
          0,
        );
        final grid = tester.widget<GridView>(find.byType(GridView));
        expect(grid.padding, EdgeInsets.zero);
        final delegate =
            grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
        expect(delegate.crossAxisSpacing, lessThanOrEqualTo(1));
        expect(delegate.mainAxisSpacing, lessThanOrEqualTo(1));
      }

      final tileSurface = find
          .descendant(
            of: find.bySemanticsLabel('Open Cafe Walk'),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Container &&
                  w.decoration is BoxDecoration &&
                  (w.decoration! as BoxDecoration).border != null,
            ),
          )
          .first;
      final decoration =
          tester.widget<Container>(tileSurface).decoration! as BoxDecoration;
      expect(
        decoration.borderRadius == null ||
            decoration.borderRadius == BorderRadius.zero,
        isTrue,
        reason: 'Project tile must use sharp 0px corners',
      );
      expect(tester.takeException(), isNull, reason: '$size layout');
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
    'LibraryPage supports list/grid toggle, filtering, sorting, and opening',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = await buildSampleStore();

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: LibraryPage(store: store),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to List view
      await tester.tap(find.byTooltip('List view'));
      await tester.pumpAndSettle();
      expect(find.text('NAME'), findsOneWidget);
      expect(find.text('CLIPS'), findsOneWidget);
      expect(find.text('DURATION'), findsOneWidget);
      expect(find.text('00:09.5'), findsOneWidget);

      // Sort by Name (Alpha Feed should appear above Cafe Walk)
      await tester.tap(find.byTooltip('Sort projects'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Alpha Feed')).dy,
        lessThan(tester.getTopLeft(find.text('Cafe Walk')).dy),
      );

      // Sort by Duration
      await tester.tap(find.byTooltip('Sort projects'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Duration'));
      await tester.pumpAndSettle();
      final projects = await store.projects();
      projects.sort((a, b) => b.duration.compareTo(a.duration));
      expect(
        tester.getTopLeft(find.text(projects.first.title)).dy,
        lessThan(tester.getTopLeft(find.text(projects.last.title)).dy),
      );

      // Switch back to Grid view and filter by template
      await tester.tap(find.byTooltip('Grid view'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('library-filter-tiktok-feed')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Alpha Feed'), findsOneWidget);
      expect(find.text('Cafe Walk'), findsNothing);

      // Search with no matches -> Reset filters
      await tester.enterText(
        find.widgetWithText(TextField, 'Filter projects'),
        'nonexistent-reel',
      );
      await tester.pumpAndSettle();
      expect(find.text('No matching projects'), findsOneWidget);
      await tester.tap(find.text('Reset filters'));
      await tester.pumpAndSettle();
      expect(find.text('Cafe Walk'), findsOneWidget);
      expect(find.text('Alpha Feed'), findsOneWidget);

      // Open a project from List view
      await tester.tap(find.byTooltip('List view'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cafe Walk'));
      await tester.pumpAndSettle();
      expect(find.byType(MapsEditorPage), findsOneWidget);

      await tester.tap(find.byTooltip('Back to projects'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alpha Feed'));
      await tester.pumpAndSettle();
      expect(find.byType(FeedEditorPage), findsOneWidget);
    },
  );

  testWidgets('SettingsPage wide & narrow render Adobe Preferences cleanly', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await AppThemeController.instance.load();

    // Wide layout (1024x768)
    await tester.binding.setSurfaceSize(const Size(1024, 768));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(theme: buildAppTheme(), home: const SettingsPage()),
    );
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byType(AppBar)).height, lessThanOrEqualTo(48));
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Interface & Accent'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('settings-nav-appearance')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings-nav-integrations')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('settings-nav-about')), findsOneWidget);

    // Verify sharp square swatch indicators (no circular glowing dots)
    final circularDots = find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration! as BoxDecoration).shape == BoxShape.circle,
    );
    expect(circularDots, findsNothing);

    // Select Sunset Ember and verify persistence
    await tester.tap(find.text('Sunset Ember'));
    await tester.pumpAndSettle();
    expect(AppThemeController.instance.value, AppThemePreset.sunsetEmber);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_theme_preset'), 'sunsetEmber');

    // Switch to Integrations and configure Google Maps API key
    await tester.tap(find.byKey(const ValueKey('settings-nav-integrations')));
    await tester.pumpAndSettle();
    expect(find.text('Not set'), findsOneWidget);
    await tester.tap(find.text('Configure Google Maps API'));
    await tester.pumpAndSettle();
    expect(find.byType(MapsKeyDialog), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(MapsKeyDialog),
        matching: find.byType(TextField),
      ),
      'adobe-studio-key',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Configured'), findsOneWidget);

    // Switch to About
    await tester.tap(find.byKey(const ValueKey('settings-nav-about')));
    await tester.pumpAndSettle();
    expect(find.text('Mr'), findsNothing);
    expect(find.byType(StudioAppBadge), findsOneWidget);
    expect(find.text('60 fps'), findsOneWidget);
    expect(find.text('Version 2 (.mockareel)'), findsOneWidget);

    // Narrow layouts (390x844 and 320x568)
    for (final size in [const Size(390, 844), const Size(320, 568)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(theme: buildAppTheme(), home: const SettingsPage()),
      );
      await tester.pumpAndSettle();
      for (final key in [
        'settings-nav-appearance',
        'settings-nav-integrations',
        'settings-nav-about',
      ]) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        final paneList = tester.widget<ListView>(
          find
              .descendant(
                of: find.byType(SettingsPage),
                matching: find.byType(ListView),
              )
              .last,
        );
        expect(paneList.padding, EdgeInsets.zero);
        expect(tester.takeException(), isNull, reason: '$size $key');
      }
    }
  });
}
