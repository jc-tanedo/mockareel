import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockareel/model/project.dart';
import 'package:mockareel/pages/feed_editor_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../support/memory_project_store.dart';

void main() {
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
}
