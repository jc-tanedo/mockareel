import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockareel/model/project.dart';
import 'package:mockareel/services/editor_session.dart';

void main() {
  test(
    'an edit during a save stays dirty until the new revision saves',
    () async {
      final writing = Completer<void>();
      final release = Completer<void>();
      final titles = <String>[];
      final session = EditorSession(
        project: ReelProject(title: 'First'),
        saveProject: (project) async {
          titles.add(project.title);
          if (titles.length == 1) {
            writing.complete();
            await release.future;
          }
        },
        onChanged: () {},
        onSaveError: () => fail('Unexpected save error'),
      );
      addTearDown(session.dispose);
      session.markDirty();
      final first = session.save();
      await writing.future;
      session.project.title = 'Second';
      session.markDirty();
      release.complete();

      expect(await first, isFalse);
      expect(session.dirty, isTrue);
      expect(await session.save(), isTrue);
      expect(session.dirty, isFalse);
      expect(titles, ['First', 'Second']);
    },
  );
}
